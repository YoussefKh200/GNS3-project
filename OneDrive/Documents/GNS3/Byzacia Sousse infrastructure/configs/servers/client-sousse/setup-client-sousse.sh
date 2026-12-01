#!/usr/bin/env bash
# ============================================================================
# BYZACIA AGRO — Sousse | Configuration du poste client (client-sousse XFCE)
# Systeme cible : Debian 12 + Bureau XFCE
# Modes :
#   sudo bash setup-client-sousse.sh install   # Installe XFCE, Firefox & clients
#   sudo bash setup-client-sousse.sh phase2    # DHCP sur VLAN 10 + noms locaux V2
#   sudo bash setup-client-sousse.sh phase3    # DNS BIND9 groupe + LDAP + NFSv4/FTP
# ============================================================================
set -euo pipefail

MODE="${1:-help}"
IFACE="${2:-$(ip -o -4 route show to default 2>/dev/null | awk '{print $5}' | head -n1)}"
if [[ -z "${IFACE}" ]]; then
    IFACE="$(ip -o link show | awk -F': ' '$2 != "lo" {print $2; exit}')"
fi

install_client_tools() {
    echo "[1/2] Installation du bureau XFCE, Firefox, SQL, SSH, DNS, LDAP, NFSv4 et FTP..."
    hostnamectl set-hostname client-sousse
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -y
    echo "lightdm shared/default-x-display-manager select lightdm" | debconf-set-selections
    echo "nslcd nslcd/ldap-uris string ldap://203.0.113.6/" | debconf-set-selections
    echo "nslcd nslcd/ldap-base string dc=byzacia,dc=tn" | debconf-set-selections

    apt-get install -y xfce4 xfce4-terminal lightdm firefox-esr open-vm-tools-desktop \
        curl dnsutils netcat-openbsd default-mysql-client openssh-client \
        ldap-utils nslcd libnss-ldapd libpam-ldapd \
        nfs-common lftp filezilla

    systemctl set-default graphical.target
    systemctl enable lightdm

    mkdir -p /etc/firefox-esr/policies /usr/share/firefox-esr/distribution
    cat >/etc/firefox-esr/policies/policies.json <<'EOF'
{
  "policies": {
    "DontCheckDefaultBrowser": true,
    "OverrideFirstRunPage": "",
    "Homepage": {
      "URL": "http://portail.sousse.byzacia.tn/",
      "Locked": false
    },
    "Preferences": {
      "network.manage-offline-status": { "Value": false, "Status": "locked" },
      "dom.security.https_only_mode": { "Value": false, "Status": "locked" },
      "network.dns.disableIPv6": { "Value": true, "Status": "locked" }
    }
  }
}
EOF
    cp /etc/firefox-esr/policies/policies.json /usr/share/firefox-esr/distribution/policies.json
    echo "[OK] Bureau XFCE et outils clients installes sur client-sousse."
}

configure_dhcp_iface() {
    mkdir -p /etc/cloud/cloud.cfg.d
    echo "network: {config: disabled}" >/etc/cloud/cloud.cfg.d/99-disable-network-config.cfg
    systemctl stop NetworkManager >/dev/null 2>&1 || true
    systemctl disable NetworkManager >/dev/null 2>&1 || true

    if command -v netplan >/dev/null 2>&1; then
        rm -f /etc/netplan/50-cloud-init.yaml
        cat >/etc/netplan/01-byzacia.yaml <<EOF
network:
  version: 2
  renderer: networkd
  ethernets:
    ${IFACE}:
      dhcp4: true
      dhcp-identifier: mac
EOF
        chmod 600 /etc/netplan/01-byzacia.yaml
        netplan apply
        networkctl reconfigure "${IFACE}" || true
    else
        cat >/etc/network/interfaces <<EOF
source /etc/network/interfaces.d/*

auto lo
iface lo inet loopback

auto ${IFACE}
iface ${IFACE} inet dhcp
EOF
        ifdown "${IFACE}" >/dev/null 2>&1 || true
        ifup "${IFACE}" || dhclient -v "${IFACE}"
    fi
    sleep 3
    ip -4 addr show "${IFACE}"
}

enable_phase2_mode() {
    echo "[PHASE 2 — VALIDATION 2 INTRA-SITE] Passage de ${IFACE} en DHCP (RT-SOUSSE)..."
    configure_dhcp_iface

    sed -i '/# BYZACIA-PHASE2/d' /etc/hosts
    cat >>/etc/hosts <<'EOF'
172.16.0.194 portail.sousse.byzacia.tn www.byzacia.tn erp.sousse.byzacia.tn app.byzacia.tn web.sousse.byzacia.tn # BYZACIA-PHASE2
172.16.0.195 db1.sousse.byzacia.tn # BYZACIA-PHASE2
172.16.0.196 db2.sousse.byzacia.tn # BYZACIA-PHASE2
EOF
    echo "[OK] Mode Validation 2 pret : bail DHCP recu et VirtualHosts accessibles par nom."
}

enable_phase3_mode() {
    echo "[PHASE 3 — VALIDATION FINALE INTER-SITES] Suppression des entrees locales /etc/hosts..."
    sed -i '/# BYZACIA-PHASE2/d' /etc/hosts
    configure_dhcp_iface

    echo "[LDAP] Configuration cliente vers OpenLDAP Tunis (ldap://203.0.113.6)..."
    cat >/etc/nslcd.conf <<'EOF'
uid nslcd
gid nslcd
uri ldap://203.0.113.6/
base dc=byzacia,dc=tn
ldap_version 3
ssl no
EOF
    chmod 600 /etc/nslcd.conf

    sed -i 's/^passwd:.*/passwd:         files systemd ldap/' /etc/nsswitch.conf
    sed -i 's/^group:.*/group:          files systemd ldap/' /etc/nsswitch.conf
    sed -i 's/^shadow:.*/shadow:         files systemd ldap/' /etc/nsswitch.conf

    pam-auth-update --enable mkhomedir --package
    systemctl enable --now nslcd

    echo "[NFSv4] Preparation du point de montage /mnt/nfs-bizerte (idmapd byzacia.tn)..."
    mkdir -p /mnt/nfs-bizerte
    if [[ -f /etc/idmapd.conf ]]; then
        sed -i 's/^#*Domain =.*/Domain = byzacia.tn/' /etc/idmapd.conf
    fi

    echo "[OK] Mode Validation 3 actif (DNS BIND9 groupe + session LDAP + client NFSv4/FTP)."
}

case "${MODE}" in
    install) install_client_tools ;;
    phase2)  enable_phase2_mode ;;
    phase3)  enable_phase3_mode ;;
    *)
        echo "Usage:"
        echo "  sudo bash $0 install             # Installe XFCE, navigateur, mysql, ldap, nfs, ftp"
        echo "  sudo bash $0 phase2 [interface]  # Configure DHCP VLAN 10 + resolution locale Phase 2"
        echo "  sudo bash $0 phase3 [interface]  # Bascule sur DNS BIND9 Tunis + LDAP PAM/NSS + NFSv4"
        exit 1
        ;;
esac
