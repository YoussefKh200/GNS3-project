#!/usr/bin/env bash
# ============================================================================
# Byzacia Agro Sousse — Preparation du client graphique Thunderbird (Debian 12)
# Modes :
#   sudo bash setup-mail-client.sh install          # Installe Thunderbird + outils TLS/SMTP
#   sudo bash setup-mail-client.sh phase2 [crt_file]# Resolution locale + confiance TLS labo
#   sudo bash setup-mail-client.sh phase3           # Bascule sur DNS BIND9 + MX du groupe
# ============================================================================
set -euo pipefail

MODE="${1:-help}"
CRT_SRC="${2:-/etc/ssl/byzacia/mail.crt}"
MAIL_HOST="mail.sousse.byzacia.tn"
MAIL_IP="172.16.0.197"

require_root() {
    [[ "${EUID}" -eq 0 ]] || {
        printf '[ERREUR] Lancez ce script avec sudo ou en tant que root.\n' >&2
        exit 1
    }
}

install_mail_client() {
    require_root
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -y
    apt-get install -y thunderbird ca-certificates dnsutils openssl swaks curl
    printf '[OK] Thunderbird et outils de test installes.\n'
    cat <<EOF
Parametres du compte dans Thunderbird :
  - user-sousse  (VLAN 10) : commercial@byzacia.tn
  - admin-sousse (VLAN 99) : admin@byzacia.tn
  - IMAP entrant : ${MAIL_HOST} | Port 993 | SSL/TLS | Mot de passe normal
  - SMTP sortant : ${MAIL_HOST} | Port 587 | STARTTLS | Mot de passe normal
EOF
}

trust_mail_cert() {
    if [[ -s "${CRT_SRC}" ]]; then
        cp "${CRT_SRC}" /usr/local/share/ca-certificates/byzacia-mail.crt
        chmod 644 /usr/local/share/ca-certificates/byzacia-mail.crt
        update-ca-certificates >/dev/null 2>&1 || true

        mkdir -p /etc/thunderbird/policies /usr/lib/thunderbird/distribution
        cat > /etc/thunderbird/policies/policies.json <<'EOF'
{
  "policies": {
    "Certificates": {
      "ImportEnterpriseRoots": true,
      "Install": [
        "/usr/local/share/ca-certificates/byzacia-mail.crt"
      ]
    }
  }
}
EOF
        cp /etc/thunderbird/policies/policies.json /usr/lib/thunderbird/distribution/policies.json 2>/dev/null || true
        printf '[OK] Certificat TLS de %s ajoute aux autorites de confiance Thunderbird & systeme.\n' "${MAIL_HOST}"
    fi
}

enable_phase2_mail() {
    require_root
    sed -i '/# BYZACIA-MAIL-PHASE2/d' /etc/hosts
    printf '%s %s mail.byzacia.tn # BYZACIA-MAIL-PHASE2\n' "${MAIL_IP}" "${MAIL_HOST}" >> /etc/hosts
    trust_mail_cert
    printf '[OK] Resolution locale de %s (%s) active pour Validation 2.\n' "${MAIL_HOST}" "${MAIL_IP}"
}

enable_phase3_mail() {
    require_root
    sed -i '/# BYZACIA-MAIL-PHASE2/d' /etc/hosts
    trust_mail_cert
    printf '[OK] Entree locale supprimee; Thunderbird utilisera le DNS BIND9 et l enregistrement MX du groupe.\n'
}

case "${MODE}" in
    install) install_mail_client ;;
    phase2)  enable_phase2_mail ;;
    phase3)  enable_phase3_mail ;;
    *)
        cat <<EOF
Usage:
  sudo bash $0 install            # Installe Thunderbird et affiche les parametres IMAP/SMTP
  sudo bash $0 phase2 [mail.crt]  # Resolution locale + import certificat TLS pour Validation 2
  sudo bash $0 phase3             # Supprime /etc/hosts pour utiliser le DNS BIND9 / MX en Phase 3
EOF
        exit 1
        ;;
esac
