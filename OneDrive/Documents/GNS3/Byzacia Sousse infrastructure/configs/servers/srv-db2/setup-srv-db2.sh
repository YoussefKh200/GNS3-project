#!/usr/bin/env bash
# ============================================================================
# BYZACIA AGRO — Sousse | Script d'installation de srv-db2 (MySQL 8 Replique RO)
# Systeme cible : Debian 12 (Bookworm) sans GUI
# Mode d'emploi :
#   1) Avec Internet temporaire : sudo bash setup-srv-db2.sh install
#   2) En Host-Only VMnet5      : sudo bash setup-srv-db2.sh network [interface]
#   3) Une fois srv-db1 joignable sur 172.16.0.195 :
#                                 sudo bash setup-srv-db2.sh replicate
# ============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:-help}"
IFACE="${2:-$(ip -o -4 route show to default 2>/dev/null | awk '{print $5}' | head -n1)}"
if [[ -z "${IFACE}" ]]; then
    IFACE="$(ip -o link show | awk -F': ' '$2 != "lo" {print $2; exit}')"
fi

install_packages() {
    echo "[1/3] Mise a jour APT et prerequis sur srv-db2..."
    hostnamectl set-hostname srv-db2
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -y
    apt-get install -y wget curl gnupg lsb-release debconf-utils openssh-server open-vm-tools \
        prometheus-node-exporter prometheus-mysqld-exporter

    echo "[2/3] Installation de MySQL 8 Server..."
    if ! command -v mysqld >/dev/null 2>&1; then
        cd /tmp
        wget -q https://dev.mysql.com/get/mysql-apt-config_0.8.40-1_all.deb -O mysql-apt-config.deb
        echo "mysql-apt-config mysql-apt-config/select-server select mysql-8.4-lts" | debconf-set-selections
        dpkg -i mysql-apt-config.deb
        apt-get update -y
        apt-get install -y mysql-server
    fi

    echo "[3/3] Application de la configuration Replique (server-id=196, read_only=ON)..."
    cp "${SCRIPT_DIR}/99-byzacia-replica.cnf" /etc/mysql/mysql.conf.d/99-byzacia-replica.cnf
    systemctl enable mysql
    systemctl restart mysql
    systemctl enable --now ssh
    systemctl enable --now prometheus-node-exporter
    echo "[OK] srv-db2 installe. Passez en Host-Only puis lancez 'network' et 'replicate'."
}

configure_static_network() {
    echo "[RESEAU] Configuration de ${IFACE} en statique VLAN 30 (172.16.0.196/27)..."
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
        - 172.16.0.196/27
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
    address 172.16.0.196/27
    gateway 172.16.0.193
    dns-nameservers 203.0.113.5 203.0.113.35
    dns-search sousse.byzacia.tn byzacia.tn
EOF
        systemctl restart networking || (ifdown "${IFACE}" && ifup "${IFACE}") || true
    fi

    if ! grep -q "db2.sousse.byzacia.tn" /etc/hosts; then
        cat >>/etc/hosts <<'EOF'
172.16.0.194 web.sousse.byzacia.tn srv-web
172.16.0.195 db1.sousse.byzacia.tn srv-db1
172.16.0.196 db2.sousse.byzacia.tn srv-db2
EOF
    fi

    sleep 1
    ip -4 addr show "${IFACE}"
    echo "[OK] Reseau Host-Only VLAN 30 actif sur srv-db2 (172.16.0.196/27)."
}

start_replication() {
    echo "[REPLICATION] Synchronisation initiale et demarrage du flux GTID depuis 172.16.0.195..."
    mysql <<'EOF'
SET GLOBAL super_read_only = OFF;
SET GLOBAL read_only = OFF;
STOP REPLICA;
RESET REPLICA ALL;
RESET BINARY LOGS AND GTIDS;
CHANGE REPLICATION SOURCE TO
    SOURCE_HOST='172.16.0.195',
    SOURCE_PORT=3306,
    SOURCE_USER='repl',
    SOURCE_PASSWORD='ByzaciaRepl_2026!',
    SOURCE_AUTO_POSITION=1,
    GET_SOURCE_PUBLIC_KEY=1;
START REPLICA;
SET GLOBAL read_only = ON;
SET GLOBAL super_read_only = ON;
EOF

    sleep 2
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
ARGS="--mysqld.address=127.0.0.1:3306 --config.my-cnf=/etc/prometheus/mysqld_exporter.cnf --collect.slave_status"
EOF
    systemctl enable --now prometheus-mysqld-exporter
    systemctl restart prometheus-mysqld-exporter

    echo "[STATUT REPLIQUE]"
    mysql -e "SHOW REPLICA STATUS\G" | grep -E "Replica_IO_Running:|Replica_SQL_Running:|Seconds_Behind_Source:|Source_Host:"
}

case "${MODE}" in
    install) install_packages ;;
    network) configure_static_network ;;
    replicate) start_replication ;;
    *)
        echo "Usage:"
        echo "  sudo bash $0 install              # Installe MySQL 8 et configure read_only=ON"
        echo "  sudo bash $0 network [interface]  # Applique l'IP statique 172.16.0.196/27 (Host-Only)"
        echo "  sudo bash $0 replicate            # Lance la replication GTID depuis srv-db1 (.195)"
        exit 1
        ;;
esac
