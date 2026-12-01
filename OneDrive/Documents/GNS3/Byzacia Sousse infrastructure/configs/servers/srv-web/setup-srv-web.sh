#!/usr/bin/env bash
# ============================================================================
# BYZACIA AGRO — Sousse | Script d'installation de srv-web (Apache2 + mod_php)
# Systeme cible : Debian 12 (Bookworm) sans GUI
# Mode d'emploi :
#   1) Avec Internet temporaire : sudo bash setup-srv-web.sh install
#   2) En Host-Only VMnet3      : sudo bash setup-srv-web.sh network [interface]
# ============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:-help}"
IFACE="${2:-$(ip -o -4 route show to default 2>/dev/null | awk '{print $5}' | head -n1)}"
if [[ -z "${IFACE}" ]]; then
    IFACE="$(ip -o link show | awk -F': ' '$2 != "lo" {print $2; exit}')"
fi

install_web_stack() {
    echo "[1/6] Installation d'Apache2, mod_php (sans php-fpm), client SQL et exporters..."
    hostnamectl set-hostname srv-web
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -y
    apt-get install -y apache2 apache2-utils libapache2-mod-php php php-mysql \
        openssl curl default-mysql-client openssh-server open-vm-tools \
        prometheus-node-exporter prometheus-apache-exporter

    echo "[2/6] Activation dynamique des modules Apache2 (a2enmod)..."
    a2dismod -f php*-fpm proxy_fcgi >/dev/null 2>&1 || true
    a2enmod rewrite ssl headers auth_basic authn_file status

    # Durcissement minimal d'en-tete serveur
    sed -i 's/^ServerTokens .*/ServerTokens Prod/' /etc/apache2/conf-available/security.conf
    sed -i 's/^ServerSignature .*/ServerSignature Off/' /etc/apache2/conf-available/security.conf

    echo "[3/6] Generation du certificat TLS pour les VirtualHosts de Sousse..."
    mkdir -p /etc/ssl/byzacia
    openssl req -x509 -nodes -days 730 -newkey rsa:2048 \
        -keyout /etc/ssl/byzacia/byzacia.key \
        -out /etc/ssl/byzacia/byzacia.crt \
        -subj "/C=TN/ST=Sousse/L=Sousse/O=Byzacia Agro/CN=portail.sousse.byzacia.tn" \
        -addext "subjectAltName=DNS:portail.sousse.byzacia.tn,DNS:www.byzacia.tn,DNS:erp.sousse.byzacia.tn,DNS:app.byzacia.tn,IP:172.16.0.194,IP:203.0.113.18"
    chmod 600 /etc/ssl/byzacia/byzacia.key

    echo "[4/6] Deploiement des deux applications (Portail & ERP CRUD) + .htaccess..."
    mkdir -p /var/www/portail-byzacia/direction /var/www/portail-byzacia/erreurs /var/www/erp-byzacia
    cp -r "${SCRIPT_DIR}/portail/." /var/www/portail-byzacia/
    cp -r "${SCRIPT_DIR}/erp/." /var/www/erp-byzacia/
    chown -R www-data:www-data /var/www/portail-byzacia /var/www/erp-byzacia

    # Compte .htpasswd pour /direction/ (utilisateur : directeur | mot de passe : ByzaciaDir2026)
    htpasswd -bc /etc/apache2/.htpasswd-direction directeur ByzaciaDir2026
    chown root:www-data /etc/apache2/.htpasswd-direction
    chmod 640 /etc/apache2/.htpasswd-direction

    echo "[5/6] Activation des deux VirtualHosts par nom (portail & erp)..."
    cp "${SCRIPT_DIR}/vhost-portail.conf" /etc/apache2/sites-available/portail-byzacia.conf
    cp "${SCRIPT_DIR}/vhost-erp.conf" /etc/apache2/sites-available/erp-byzacia.conf
    a2dissite 000-default.conf >/dev/null 2>&1 || true
    a2ensite portail-byzacia.conf erp-byzacia.conf

    apache2ctl configtest
    systemctl enable --now apache2
    systemctl reload apache2

    echo "[6/6] Activation de SSH et des agents Prometheus (:9100 et :9117)..."
    systemctl enable --now ssh
    systemctl enable --now prometheus-node-exporter
    systemctl enable --now prometheus-apache-exporter

    echo "[OK] srv-web operationnel !"
    apache2ctl -S
}

configure_static_network() {
    echo "[RESEAU] Configuration de ${IFACE} en statique VLAN 30 (172.16.0.194/27)..."
    mkdir -p /etc/cloud/cloud.cfg.d
    echo "network: {config: disabled}" >/etc/cloud/cloud.cfg.d/99-disable-network-config.cfg

    if command -v netplan >/dev/null 2>&1; then
        rm -f /etc/netplan/50-cloud-init.yaml
        cat >/etc/netplan/01-byzacia.yaml <<EOF
network:
  version: 2
  renderer: networkd
  ethernets:
    ${IFACE}:
      dhcp4: false
      addresses:
        - 172.16.0.194/27
      routes:
        - to: default
          via: 172.16.0.193
      nameservers:
        search: [sousse.byzacia.tn, byzacia.tn]
        addresses: [203.0.113.5, 203.0.113.35]
EOF
        chmod 600 /etc/netplan/01-byzacia.yaml
        netplan apply
    else
        cat >/etc/network/interfaces <<EOF
source /etc/network/interfaces.d/*

auto lo
iface lo inet loopback

auto ${IFACE}
iface ${IFACE} inet static
    address 172.16.0.194/27
    gateway 172.16.0.193
    dns-nameservers 203.0.113.5 203.0.113.35
    dns-search sousse.byzacia.tn byzacia.tn
EOF
        systemctl restart networking || (ifdown "${IFACE}" && ifup "${IFACE}") || true
    fi

    if ! grep -q "web.sousse.byzacia.tn" /etc/hosts; then
        cat >>/etc/hosts <<'EOF'
172.16.0.194 web.sousse.byzacia.tn portail.sousse.byzacia.tn erp.sousse.byzacia.tn www.byzacia.tn app.byzacia.tn srv-web
172.16.0.195 db1.sousse.byzacia.tn srv-db1
172.16.0.196 db2.sousse.byzacia.tn srv-db2
EOF
    fi

    sleep 1
    ip -4 addr show "${IFACE}"
    echo "[OK] Reseau Host-Only VLAN 30 actif sur srv-web (172.16.0.194/27)."
}

case "${MODE}" in
    install) install_web_stack ;;
    network) configure_static_network ;;
    *)
        echo "Usage:"
        echo "  sudo bash $0 install              # Installe Apache2, mod_php, VHosts, .htaccess, CRUD"
        echo "  sudo bash $0 network [interface]  # Applique l'IP statique 172.16.0.194/27 (Host-Only)"
        exit 1
        ;;
esac
