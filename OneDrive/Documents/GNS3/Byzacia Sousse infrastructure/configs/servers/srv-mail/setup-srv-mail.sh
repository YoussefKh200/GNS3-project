#!/usr/bin/env bash
# ============================================================================
# Byzacia Agro Sousse — Postfix + Dovecot Mail Server (Debian 12)
# Modes :
#   sudo bash setup-srv-mail.sh install              # Install Postfix, Dovecot, LDAP & Exporter
#   sudo bash setup-srv-mail.sh network [interface]  # Static IP 172.16.0.197/27 on VLAN 30
#   sudo bash setup-srv-mail.sh phase2 [mail_pass]   # Validation 2 (Week 6): Local IMAPS + Authenticated SMTP (VLAN 10 <-> VLAN 99)
#   sudo bash setup-srv-mail.sh phase3               # Validation 3 (Final): Central OpenLDAP (Tunis 203.0.113.6)
#   sudo bash setup-srv-mail.sh test user@byzacia.tn # Test mailbox resolution & Postfix/Dovecot syntax
# ============================================================================
set -euo pipefail

MODE="${1:-help}"
IFACE="${2:-$(ip -o -4 route show to default 2>/dev/null | awk '{print $5}' | head -n1)}"
if [[ -z "${IFACE}" ]]; then
    IFACE="$(ip -o link show | awk -F': ' '$2 != "lo" {print $2; exit}')"
fi

MAIL_IP="172.16.0.197"
MAIL_HOST="mail.sousse.byzacia.tn"
MAIL_DOMAIN_DEFAULT="byzacia.tn"
PUBLIC_IP="203.0.113.21"
DNS_PRIMARY="203.0.113.5"
DNS_SECONDARY="203.0.113.35"

fail() {
    printf '[ERREUR] %s\n' "$*" >&2
    exit 1
}

require_root() {
    [[ "${EUID}" -eq 0 ]] || fail "Lancez ce script avec sudo ou en tant que root."
}

prompt_default() {
    local prompt="$1"
    local default="$2"
    local variable="$3"
    local value
    read -r -p "${prompt} [${default}]: " value
    printf -v "${variable}" '%s' "${value:-${default}}"
}

ensure_vmail_and_tls() {
    local domain="${1:-${MAIL_DOMAIN_DEFAULT}}"
    if ! getent group vmail >/dev/null; then
        groupadd --system --gid 5000 vmail
    fi
    if ! id vmail >/dev/null 2>&1; then
        useradd --system --uid 5000 --gid vmail --home-dir /var/vmail \
            --create-home --shell /usr/sbin/nologin vmail
    fi
    install -d -o vmail -g vmail -m 0750 /var/vmail
    install -d -m 0755 /etc/ssl/byzacia

    if [[ ! -s /etc/ssl/byzacia/mail.key || ! -s /etc/ssl/byzacia/mail.crt ]]; then
        openssl req -x509 -nodes -days 730 -newkey rsa:2048 \
            -keyout /etc/ssl/byzacia/mail.key \
            -out /etc/ssl/byzacia/mail.crt \
            -subj "/C=TN/ST=Sousse/L=Sousse/O=Byzacia Agro/CN=${MAIL_HOST}" \
            -addext "subjectAltName=DNS:${MAIL_HOST},DNS:mail.${domain},IP:${MAIL_IP},IP:${PUBLIC_IP}"
        chmod 600 /etc/ssl/byzacia/mail.key
        chmod 644 /etc/ssl/byzacia/mail.crt
    fi
}

write_common_dovecot_and_postfix() {
    local domain="$1"
    local mailbox_maps="$2"

    cat > /etc/dovecot/conf.d/99-byzacia-mail.conf <<EOF
protocols = imap pop3 lmtp
mail_location = maildir:/var/vmail/%d/%n/Maildir
mail_uid = vmail
mail_gid = vmail
ssl = required
ssl_cert = </etc/ssl/byzacia/mail.crt
ssl_key = </etc/ssl/byzacia/mail.key

service auth {
  unix_listener /var/spool/postfix/private/auth {
    mode = 0660
    user = postfix
    group = postfix
  }
}

service lmtp {
  unix_listener /var/spool/postfix/private/dovecot-lmtp {
    mode = 0600
    user = postfix
    group = postfix
  }
}

protocol lmtp {
  postmaster_address = postmaster@${domain}
}
EOF

    postconf -e "myhostname = ${MAIL_HOST}"
    postconf -e "mydomain = ${domain}"
    postconf -e 'myorigin = $mydomain'
    postconf -e 'mydestination = $myhostname, localhost.$mydomain, localhost'
    postconf -e 'inet_interfaces = all'
    postconf -e 'inet_protocols = ipv4'
    postconf -e 'mynetworks = 127.0.0.0/8'
    postconf -e 'smtpd_relay_restrictions = permit_mynetworks, permit_sasl_authenticated, reject_unauth_destination'
    postconf -e 'smtpd_sasl_type = dovecot'
    postconf -e 'smtpd_sasl_path = private/auth'
    postconf -e 'smtpd_sasl_auth_enable = no'
    postconf -e 'smtpd_tls_security_level = may'
    postconf -e 'smtpd_tls_auth_only = yes'
    postconf -e 'smtpd_tls_cert_file = /etc/ssl/byzacia/mail.crt'
    postconf -e 'smtpd_tls_key_file = /etc/ssl/byzacia/mail.key'
    postconf -e "virtual_mailbox_domains = ${domain}"
    postconf -e "virtual_mailbox_maps = ${mailbox_maps}"
    postconf -e 'virtual_mailbox_base = /var/vmail'
    postconf -e 'virtual_uid_maps = static:5000'
    postconf -e 'virtual_gid_maps = static:5000'
    postconf -e 'virtual_transport = lmtp:unix:private/dovecot-lmtp'

    if ! grep -q '^submission[[:space:]]' /etc/postfix/master.cf; then
        cat >> /etc/postfix/master.cf <<'EOF'

submission inet n       -       y       -       -       smtpd
  -o syslog_name=postfix/submission
  -o smtpd_tls_security_level=encrypt
  -o smtpd_sasl_auth_enable=yes
  -o smtpd_relay_restrictions=permit_sasl_authenticated,reject
  -o smtpd_recipient_restrictions=permit_sasl_authenticated,reject
EOF
    fi
}

install_mail_stack() {
    require_root
    [[ -r /etc/os-release ]] || fail "Distribution Linux non identifiee."
    # shellcheck disable=SC1091
    . /etc/os-release
    [[ "${ID:-}" == "debian" && "${VERSION_ID:-}" == "12" ]] ||
        fail "Ce script cible Debian 12; systeme detecte: ${PRETTY_NAME:-inconnu}."

    hostnamectl set-hostname srv-mail
    export DEBIAN_FRONTEND=noninteractive
    printf '%s\n' \
        'postfix postfix/main_mailer_type select Internet Site' \
        'postfix postfix/mailname string byzacia.tn' | debconf-set-selections

    apt-get update -y
    apt-get install -y postfix postfix-ldap dovecot-core dovecot-imapd dovecot-pop3d \
        dovecot-lmtpd dovecot-ldap ldap-utils openssl ca-certificates openssh-server \
        open-vm-tools swaks curl prometheus-node-exporter

    systemctl enable --now ssh prometheus-node-exporter
    printf '[OK] Paquets Postfix, Dovecot, LDAP et Prometheus installes sur srv-mail.\n'
}

configure_static_network() {
    require_root
    [[ -n "${IFACE}" ]] || fail "Interface reseau introuvable; passez-la en argument."
    [[ "${IFACE}" != "lo" ]] || fail "L'interface loopback ne peut pas etre configuree."

    mkdir -p /etc/cloud/cloud.cfg.d
    printf '%s\n' 'network: {config: disabled}' > /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg

    if command -v netplan >/dev/null 2>&1; then
        rm -f /etc/netplan/50-cloud-init.yaml
        cat > /etc/netplan/01-byzacia-mail.yaml <<EOF
network:
  version: 2
  renderer: networkd
  ethernets:
    ${IFACE}:
      dhcp4: false
      addresses:
        - ${MAIL_IP}/27
      routes:
        - to: default
          via: 172.16.0.193
      nameservers:
        search: [sousse.byzacia.tn, byzacia.tn]
        addresses: [${DNS_PRIMARY}, ${DNS_SECONDARY}]
EOF
        chmod 600 /etc/netplan/01-byzacia-mail.yaml
        netplan apply
    else
        cat > /etc/network/interfaces <<EOF
source /etc/network/interfaces.d/*

auto lo
iface lo inet loopback

auto ${IFACE}
iface ${IFACE} inet static
    address ${MAIL_IP}/27
    gateway 172.16.0.193
    dns-nameservers ${DNS_PRIMARY} ${DNS_SECONDARY}
    dns-search sousse.byzacia.tn byzacia.tn
EOF
        systemctl restart networking || true
    fi

    sed -i '/# BYZACIA-MAIL/d' /etc/hosts
    cat >> /etc/hosts <<EOF
172.16.0.194 portail.sousse.byzacia.tn erp.sousse.byzacia.tn srv-web # BYZACIA-MAIL
172.16.0.195 db1.sousse.byzacia.tn srv-sgbd # BYZACIA-MAIL
${MAIL_IP} ${MAIL_HOST} mail.byzacia.tn srv-mail # BYZACIA-MAIL
EOF
    sleep 1
    ip -4 addr show "${IFACE}"
    printf '[OK] Reseau Host-Only VLAN 30 configure sur %s (%s/27).\n' "${IFACE}" "${MAIL_IP}"
}

configure_phase2_local_mail() {
    require_root
    command -v postfix >/dev/null 2>&1 || fail "Installez d'abord les paquets avec le mode install."

    local mail_pass="${2:-ByzaciaMail2026!}"
    local domain="${MAIL_DOMAIN_DEFAULT}"
    ensure_vmail_and_tls "${domain}"

    local hash_pw
    hash_pw="$(doveadm pw -s SHA512-CRYPT -p "${mail_pass}")"

    umask 077
    cat > /etc/dovecot/users-phase2 <<EOF
commercial@${domain}:${hash_pw}:5000:5000::/var/vmail/${domain}/commercial::
direction@${domain}:${hash_pw}:5000:5000::/var/vmail/${domain}/direction::
admin@${domain}:${hash_pw}:5000:5000::/var/vmail/${domain}/admin::
EOF
    chown root:dovecot /etc/dovecot/users-phase2
    chmod 640 /etc/dovecot/users-phase2

    cat > /etc/dovecot/conf.d/auth-phase2.conf.ext <<'EOF'
passdb {
  driver = passwd-file
  args = scheme=SHA512-CRYPT username_format=%Lu /etc/dovecot/users-phase2
}

userdb {
  driver = static
  args = uid=vmail gid=vmail home=/var/vmail/%d/%n
}
EOF

    cat > /etc/dovecot/conf.d/10-auth.conf <<'EOF'
disable_plaintext_auth = yes
auth_mechanisms = plain login
auth_username_format = %Lu
!include auth-phase2.conf.ext
EOF

    cat > /etc/postfix/vmailbox-phase2 <<EOF
commercial@${domain}    ${domain}/commercial/Maildir/
direction@${domain}     ${domain}/direction/Maildir/
admin@${domain}         ${domain}/admin/Maildir/
EOF
    postmap /etc/postfix/vmailbox-phase2

    write_common_dovecot_and_postfix "${domain}" "hash:/etc/postfix/vmailbox-phase2"

    postfix check
    doveconf -n >/dev/null
    systemctl enable dovecot postfix
    systemctl restart dovecot
    systemctl restart postfix

    printf '[OK] Mode Validation 2 (Intra-Site) actif sur %s !\n' "${MAIL_HOST}"
    printf '     Comptes locaux prets pour test inter-VLAN (IMAPS :993 & SMTP STARTTLS :587) :\n'
    printf '       - VLAN 10 (user-sousse)  : commercial@%s\n' "${domain}"
    printf '       - VLAN 99 (admin-sousse) : admin@%s\n' "${domain}"
    printf '       - VLAN 20 (direction)    : direction@%s\n' "${domain}"
}

configure_phase3_ldap_mail() {
    require_root
    command -v postfix >/dev/null 2>&1 || fail "Installez d'abord les paquets avec le mode install."

    local MAIL_DOMAIN LDAP_URI LDAP_BASE_DN LDAP_BIND_DN LDAP_BIND_PASSWORD
    local LDAP_USER_FILTER LDAP_BIND_CONFIG
    prompt_default "Domaine de messagerie" "${MAIL_DOMAIN_DEFAULT}" MAIL_DOMAIN
    prompt_default "URI LDAP du groupe (StartTLS actif)" "ldap://203.0.113.6/" LDAP_URI
    prompt_default "Base de recherche LDAP" "dc=byzacia,dc=tn" LDAP_BASE_DN
    prompt_default "Filtre utilisateur (attribut mail)" \
        '(&(objectClass=posixAccount)(mail=%u))' LDAP_USER_FILTER
    read -r -p "DN de lecture LDAP (laisser vide si lecture anonyme autorisee): " LDAP_BIND_DN
    LDAP_BIND_PASSWORD=""
    LDAP_BIND_CONFIG="bind = no"
    if [[ -n "${LDAP_BIND_DN}" ]]; then
        read -r -s -p "Mot de passe du compte de lecture LDAP: " LDAP_BIND_PASSWORD
        printf '\n'
        [[ -n "${LDAP_BIND_PASSWORD}" ]] || fail "Le mot de passe LDAP ne peut pas etre vide."
        LDAP_BIND_CONFIG="bind = yes
bind_dn = ${LDAP_BIND_DN}
bind_pw = ${LDAP_BIND_PASSWORD}"
    fi

    ensure_vmail_and_tls "${MAIL_DOMAIN}"

    umask 077
    cat > /etc/dovecot/dovecot-ldap.conf.ext <<EOF
uris = ${LDAP_URI}
base = ${LDAP_BASE_DN}
ldap_version = 3
tls = yes
tls_require_cert = demand
auth_bind = yes
pass_filter = ${LDAP_USER_FILTER}
pass_attrs = mail=user
EOF
    if [[ -n "${LDAP_BIND_DN}" ]]; then
        cat >> /etc/dovecot/dovecot-ldap.conf.ext <<EOF
dn = ${LDAP_BIND_DN}
dnpass = ${LDAP_BIND_PASSWORD}
EOF
    fi
    chown root:dovecot /etc/dovecot/dovecot-ldap.conf.ext
    chmod 640 /etc/dovecot/dovecot-ldap.conf.ext

    cat > /etc/dovecot/conf.d/auth-ldap.conf.ext <<'EOF'
passdb {
  driver = ldap
  args = /etc/dovecot/dovecot-ldap.conf.ext
}

userdb {
  driver = static
  args = uid=vmail gid=vmail home=/var/vmail/%d/%n
}
EOF

    cat > /etc/dovecot/conf.d/10-auth.conf <<'EOF'
disable_plaintext_auth = yes
auth_mechanisms = plain login
auth_username_format = %Lu
!include auth-ldap.conf.ext
EOF

    cat > /etc/postfix/ldap-mailboxes.cf <<EOF
server_host = ${LDAP_URI}
search_base = ${LDAP_BASE_DN}
version = 3
start_tls = yes
tls_ca_cert_file = /etc/ssl/certs/ca-certificates.crt
tls_require_cert = yes
${LDAP_BIND_CONFIG}
query_filter = (&(objectClass=posixAccount)(mail=%s))
result_attribute = mail
EOF
    chmod 600 /etc/postfix/ldap-mailboxes.cf

    write_common_dovecot_and_postfix "${MAIL_DOMAIN}" "ldap:/etc/postfix/ldap-mailboxes.cf"

    postfix check
    doveconf -n >/dev/null
    systemctl enable dovecot postfix
    systemctl restart dovecot
    systemctl restart postfix

    printf '[OK] Mode Validation 3 (OpenLDAP inter-sites) actif sur %s !\n' "${MAIL_HOST}"
}

test_mail_stack() {
    require_root
    local recipient="${2:-commercial@byzacia.tn}"
    postfix check
    doveconf -n >/dev/null
    local maps
    maps="$(postconf -h virtual_mailbox_maps)"
    printf 'Verification de la boite %s via %s :\n' "${recipient}" "${maps}"
    local result
    result="$(postmap -q "${recipient}" "${maps}")"
    [[ -n "${result}" ]] || fail "Destinataire ${recipient} introuvable dans ${maps}."
    printf '  -> %s\n' "${result}"
    ss -lntp | grep -E ':(25|587|993|995)\b'
}

case "${MODE}" in
    install)   install_mail_stack ;;
    network)   configure_static_network ;;
    phase2)    configure_phase2_local_mail "$@" ;;
    phase3|configure) configure_phase3_ldap_mail ;;
    test)      test_mail_stack "$@" ;;
    *)
        cat <<EOF
Usage:
  sudo bash $0 install                 # Installe Postfix, Dovecot, LDAP et Node Exporter
  sudo bash $0 network [interface]     # Configure ${MAIL_IP}/27 sur VLAN 30 (Host-Only)
  sudo bash $0 phase2 [mot_de_passe]   # Validation 2 (Semaine 6) : comptes locaux inter-VLAN
  sudo bash $0 phase3                  # Validation 3 (Janvier 2027) : bascule sur OpenLDAP Tunis
  sudo bash $0 test [email]            # Verifie la resolution de boite et les ports (25/587/993/995)
EOF
        exit 1
        ;;
esac
