#!/usr/bin/env bash
# ============================================================================
# BYZACIA AGRO — Sousse | Script d'installation de srv-db1 (MySQL 8 Source)
# Systeme cible : Debian 12 (Bookworm) sans GUI
# Mode d'emploi :
#   Phase A (avec acces Internet temporaire lors de la preparation de la VM) :
#     sudo bash setup-srv-db1.sh install
#   Phase B (une fois la carte VMware basculee en Host-Only VMnet4 / VLAN 30) :
#     sudo bash setup-srv-db1.sh network [nom_interface]
# ============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:-help}"
IFACE="${2:-$(ip -o -4 route show to default 2>/dev/null | awk '{print $5}' | head -n1)}"
if [[ -z "${IFACE}" ]]; then
    IFACE="$(ip -o link show | awk -F': ' '$2 != "lo" {print $2; exit}')"
fi

install_packages_and_db() {
    echo "[1/5] Mise a jour APT et prerequis sur srv-db1..."
    hostnamectl set-hostname srv-db1
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -y
    apt-get install -y wget curl gnupg lsb-release debconf-utils openssh-server open-vm-tools \
        prometheus-node-exporter prometheus-mysqld-exporter

    echo "[2/5] Installation de MySQL 8 Server..."
    if ! command -v mysqld >/dev/null 2>&1; then
        cd /tmp
        wget -q https://dev.mysql.com/get/mysql-apt-config_0.8.40-1_all.deb -O mysql-apt-config.deb
        echo "mysql-apt-config mysql-apt-config/select-server select mysql-8.4-lts" | debconf-set-selections
        dpkg -i mysql-apt-config.deb
        apt-get update -y
        apt-get install -y mysql-server
    fi

    echo "[3/5] Application de la configuration Source (server-id=195, GTID, ROW)..."
    cp "${SCRIPT_DIR}/99-byzacia-source.cnf" /etc/mysql/mysql.conf.d/99-byzacia-source.cnf
    systemctl enable mysql
    systemctl restart mysql

    echo "[4/5] Creation de la base 'byzacia', des tables (InnoDB/MyISAM/MEMORY) et des comptes..."
    mysql < "${SCRIPT_DIR}/init-byzacia.sql"

    echo "[5/5] Configuration des exporters Prometheus (:9100 et :9104)..."
    mkdir -p /etc/prometheus
    cat >/etc/prometheus/mysqld_exporter.cnf <<'EOF'
[client]
host=127.0.0.1
port=3306
user=exporter
password=ByzaciaMon_2026!
EOF
    chown prometheus:prometheus /etc/prometheus/mysqld_exporter.cnf
    chmod 600 /etc/prometheus/mysqld_exporter.cnf

    cat >/etc/default/prometheus-mysqld-exporter <<'EOF'
ARGS="--mysqld.address=127.0.0.1:3306 --config.my-cnf=/etc/prometheus/mysqld_exporter.cnf"
EOF

    systemctl enable --now ssh
    systemctl enable --now prometheus-node-exporter
    systemctl restart prometheus-mysqld-exporter
    systemctl enable prometheus-mysqld-exporter

    echo "[OK] srv-db1 installe avec succes !"
    mysql -e "SHOW TABLE STATUS FROM byzacia\G" | grep -E "Name:|Engine:"
}

configure_static_network() {
    echo "[RESEAU] Configuration de ${IFACE} en statique VLAN 30 (172.16.0.195/27)..."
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
        - 172.16.0.195/27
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
    address 172.16.0.195/27
    gateway 172.16.0.193
    dns-nameservers 203.0.113.5 203.0.113.35
    dns-search sousse.byzacia.tn byzacia.tn
EOF
        systemctl restart networking || (ifdown "${IFACE}" && ifup "${IFACE}") || true
    fi

    if ! grep -q "db1.sousse.byzacia.tn" /etc/hosts; then
        cat >>/etc/hosts <<'EOF'
172.16.0.194 web.sousse.byzacia.tn srv-web
172.16.0.195 db1.sousse.byzacia.tn srv-db1
172.16.0.196 db2.sousse.byzacia.tn srv-db2
EOF
    fi

    sleep 1
    ip -4 addr show "${IFACE}"
    echo "[OK] Reseau Host-Only VLAN 30 actif sur srv-db1 (172.16.0.195/27)."
}

case "${MODE}" in
    install) install_packages_and_db ;;
    network) configure_static_network ;;
    *)
        echo "Usage:"
        echo "  sudo bash $0 install              # Installe MySQL 8, base byzacia et exporters"
        echo "  sudo bash $0 network [interface]  # Applique l'IP statique 172.16.0.195/27 (Host-Only)"
        exit 1
        ;;
esac
