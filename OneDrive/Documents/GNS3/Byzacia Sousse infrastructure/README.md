# Byzacia Agro — Sousse Regional Branch Infrastructure

![GNS3](https://img.shields.io/badge/GNS3-2.2.61-2C5282?style=flat-square&logo=gns3&logoColor=white)
![Cisco IOS](https://img.shields.io/badge/Cisco_IOS-c7200_%7C_c3725-1BA0D7?style=flat-square&logo=cisco&logoColor=white)
![VMware](https://img.shields.io/badge/VMware_Workstation-Host--Only-607078?style=flat-square&logo=vmware&logoColor=white)
![Debian 12](https://img.shields.io/badge/Debian-12_Bookworm-A81D33?style=flat-square&logo=debian&logoColor=white)
![Apache2 + PHP](https://img.shields.io/badge/Apache_2.4-mod__php_8.2-D22128?style=flat-square&logo=apache&logoColor=white)
![MySQL 8.4](https://img.shields.io/badge/Oracle_MySQL-8.4_LTS-4479A1?style=flat-square&logo=mysql&logoColor=white)

Complete **Systems & Network Infrastructure** for the **Sousse Regional Branch** of **Byzacia Agro** (Tunisian Extra Virgin Olive Oil enterprise), built and validated end-to-end in **GNS3** and **VMware Workstation (Host-Only)**.

The Sousse branch operates an **IPv4-only (`172.16.0.0/22`)** enterprise network segmented with **VLSM**, a redundant **Spanning Tree + EtherChannel** switching core, **Router-on-a-Stick** inter-VLAN routing with **100% Cisco ACL packet filtering**, a **2-tier Web & Database backend** (`Apache2 + mod_php` and `Oracle MySQL 8.4 LTS`), and a dedicated **Mail Server (`srv-mail` — `Postfix + Dovecot` over `TLSv1.3`)** serving segregated Employee (`VLAN 10`) and IT Administrator (`VLAN 99`) workstations.

---

## 1. Architecture & Network Topology

```mermaid
flowchart TD
    FAI["Atlas Telecom FAI — Router R2<br/>203.0.113.133/30 (Phase 3 WAN)"]
    RT["RT-SOUSSE (Cisco c7200)<br/>WAN Gi0/0: 203.0.113.134/30<br/>LAN Gi1/0: 802.1Q Trunk (.10, .20, .30, .99)"]
    CORE["SW-CORE (Cisco c3725)<br/>STP Primary Root (Priority 4096)"]
    ACC1["SW-ACC1 (Cisco c3725)<br/>Workstations Access Switch"]
    ACC2["SW-ACC2 (Cisco c3725)<br/>Servers Access Switch — STP Secondary (8192)"]

    USER["user-sousse (Debian 12 XFCE)<br/>VLAN 10 — DHCP 172.16.0.11/25<br/>Public Frontend Access Only"]
    ADMIN["admin-sousse (Debian 12 XFCE)<br/>VLAN 99 — DHCP 172.16.0.230/28<br/>Full Admin (ERP CRUD, SQL, SSH)"]
    WEB["srv-web (Debian 12 CLI)<br/>VLAN 30 — Static 172.16.0.194/27<br/>Apache2 + libapache2-mod-php"]
    SGBD["srv-sgbd (Debian 12 CLI)<br/>VLAN 30 — Static 172.16.0.195/27<br/>Oracle MySQL 8.4 LTS"]
    MAIL["srv-mail (Debian 12 CLI)<br/>VLAN 30 — Static 172.16.0.197/27<br/>Postfix + Dovecot (IMAPS/STARTTLS)"]

    FAI -.->|"Gi0/0 (DENY_PRIVATE_IP)"| RT
    RT ---|"Gi1/0 ↔ Fa1/0 (802.1Q Trunk)"| CORE
    CORE ===|"Po1 (Fa1/1–2 · 200 Mbps)"| ACC1
    CORE ===|"Po2 (Fa1/3–4 · 200 Mbps)"| ACC2
    ACC1 ===|"Po3 (Fa1/3–4 · 200 Mbps)"| ACC2

    ACC1 ---|"Fa1/5 (VLAN 10)"| USER
    ACC1 ---|"Fa1/8 (VLAN 99)"| ADMIN
    ACC2 ---|"Fa1/5 (VLAN 30)"| WEB
    ACC2 ---|"Fa1/6 (VLAN 30)"| SGBD
    ACC2 ---|"Fa1/10 (VLAN 30)"| MAIL
```

---

## 2. Key Technical Highlights

### Layer 2 Switching (`SW-CORE`, `SW-ACC1`, `SW-ACC2`)
* **VLAN Segmentation:** `VLAN 10 (COMMERCIAL)`, `VLAN 20 (DIRECTION)`, `VLAN 30 (SERVEURS)`, `VLAN 99 (ADMIN-IT)`, plus an unrouted parking **`VLAN 999 (UNUSED-NATIVE)`** (`vtp transparent`).
* **Link Aggregation (EtherChannel):** Three 2-link bundles (`Po1`, `Po2`, `Po3`) providing `200 Mbps` trunk bandwidth and sub-second link failover across the switch triangle.
* **Deterministic Spanning Tree (STP):** `SW-CORE` elected Primary Root Bridge (`priority 4096`), `SW-ACC2` Secondary Root (`priority 8192`), and `spanning-tree portfast` enabled on access ports.
* **Layer-2 Hardening:** Native VLAN moved off `VLAN 1` to `VLAN 999`, explicit VLAN pruning on all trunks (`allowed vlan 10,20,30,99`), and unused ports administratively shut down into `VLAN 999`.

### Layer 3 Routing, NAT & Firewalling (`RT-SOUSSE`)
* **Router-on-a-Stick:** `802.1Q` sub-interfaces (`Gi1/0.10`, `.20`, `.30`, `.99`, `.999`) providing inter-VLAN routing.
* **Centralized DHCPv4 Server:** Dynamic IPv4 pools on `RT-SOUSSE` with gateway/SVI exclusions (`172.16.0.1–.10`, `.129–.138`, `.225–.229`).
* **Zero Host Firewalls — 100% Cisco Extended ACLs:**
  * `DENY_PRIVATE_IP` (`Gi0/0 in/out`): Blocks RFC 1918 spoofing/leaks on the public WAN interface.
  * `ACL-VLAN-USERS` (`Gi1/0.10 in`, `Gi1/0.20 in`): Permits HTTP/HTTPS, DNS, DHCP, LDAP, NFSv4, and Passive FTP while dropping SSH (`:22`), direct MySQL (`:3306`), and `VLAN 99` access.
  * `ACL-PROTECT-SERVEURS` (`Gi1/0.30 out`): Protects the server farm from both internal VLANs and external WAN sites, restricting `:22` and `:3306` strictly to `VLAN 99` and authorized Sfax DBA/Prometheus hosts.
  * `ACL-VTY-ADMIN`: Locks Cisco SSHv2 (`RSA 2048`) strictly to `172.16.0.224/28` (`VLAN 99`).
* **NAT / PAT Publication:** `1-to-1` Static NAT for `srv-web` (`203.0.113.18`) and `srv-sgbd` (`203.0.113.19`), plus `PAT overload` on `203.0.113.17` for client subnets.

### 2-Tier Web & Database Stack (`VLAN 30`)
* **`srv-web` (`172.16.0.194` — Apache 2.4 + Embedded `mod_php` 8.2):**
  * Modular architecture (`rewrite`, `ssl`, `headers`, `auth_basic`, `status`) with `ServerTokens Prod` and multi-SAN RSA-2048 X.509 TLS.
  * **VirtualHost 1 (`portail.sousse.byzacia.tn`):** Dynamic olive-oil Frontend displaying live harvest KPIs from MySQL, variety/status/sort filters, batch cards with oleic acidity gauges, interactive traceability certificates, and an export pallet calculator. Hides all admin links from regular users while automatically rendering an **Admin IT Ribbon** for `VLAN 99`.
  * **VirtualHost 2 (`erp.sousse.byzacia.tn`):** Full PHP/MySQLi prepared-statement **CRUD** portal + Web SQL Console (`/sql.php`), restricted via `.htaccess` (`Require ip 172.16.0.224/28`) so non-admin VLANs receive a custom `403 Forbidden` page.
  * **Prometheus Exporters:** Node Exporter (`:9100`) & Apache Exporter (`:9117`).
* **`srv-sgbd` (`172.16.0.195` — Oracle MySQL 8.4 LTS):**
  * **Per-Table Storage Engines:** `lots_huile` & `commandes_clients` (`InnoDB` ACID transactions + `ON DELETE RESTRICT` Foreign Keys), `journal_visites` (`MyISAM` append-only visit log), and `cache_indicateurs` (`MEMORY` RAM cache).
  * **Origin-Locked `'user'@'host'` Grants:** `'app_byzacia'@'172.16.0.194'` locked to `srv-web`, and multi-origin `'gestion'` accounts demonstrating distinct privileges per source IP (`ALL PRIVILEGES` from `VLAN 99`, `DML+DDL` from Sfax DBA `.36`, `SELECT`-only from `srv-web`).
  * **GTID Binary Logging & Exporters:** Configured with `gtid_mode=ON`, `binlog_format=ROW`, `skip-name-resolve=ON`, Node Exporter (`:9100`), and MySQLd Exporter (`:9104`).

---

## 3. IP Addressing Plan

### Private VLSM Plan (`172.16.0.0/22`)

| VLAN | Name | Subnet & Mask | Usable Hosts | Gateway (`RT-SOUSSE`) | Allocation |
| :---: | :--- | :--- | :---: | :--- | :--- |
| **10** | `COMMERCIAL` | `172.16.0.0/25` (`255.255.255.128`) | 126 | `172.16.0.1` | DHCP (`.11+` → `user-sousse = .11`) |
| **20** | `DIRECTION` | `172.16.0.128/26` (`255.255.255.192`) | 62 | `172.16.0.129` | DHCP (`.139+`) |
| **30** | `SERVEURS` | `172.16.0.192/27` (`255.255.255.224`) | 30 | `172.16.0.193` | Static (`srv-web = .194`, `srv-sgbd = .195`, `srv-mail = .197`) |
| **99** | `ADMIN-IT` | `172.16.0.224/28` (`255.255.255.240`) | 14 | `172.16.0.225` | Switches `.227–.229` · DHCP `.230+` (`admin-sousse = .230`) |
| **999** | `UNUSED-NATIVE` | *Unrouted* | — | `Gi1/0.999` (no IP) | Native trunk VLAN & disabled ports |

### Public Block & WAN Link (`203.0.113.16/28` & `203.0.113.132/30`)
* **WAN Point-to-Point:** `203.0.113.133/30` (FAI `R2`) ↔ `203.0.113.134/30` (`RT-SOUSSE Gi0/0`)
* **Public NAT/PAT Pool:** `.17` = Client PAT Overload · `.18` = Static NAT `srv-web` · `.19` = Static NAT `srv-sgbd` · `.21` = optional mail NAT (`srv-mail`)

---

## 4. Repository Structure

```text
Byzacia Sousse infrastructure/
├── Byzacia Sousse infrastructure.gns3      # Main GNS3 2.2.61 topology (8 nodes)
├── README.md                               # Project overview (this file)
├── configs/
│   ├── network/                            # Cisco IOS configurations
│   │   ├── RT-SOUSSE.cfg                   # Router-on-a-Stick, DHCP, ACLs, NAT/PAT, SSHv2
│   │   ├── SW-CORE.cfg                     # Root Bridge (4096), Po1/Po2 Trunks
│   │   ├── SW-ACC1.cfg                     # User (VLAN 10) & Admin (VLAN 99) Access Switch
│   │   ├── SW-ACC2.cfg                     # Web & SGBD (VLAN 30) Server Switch
│   │   └── R2-FAI-MOCK.cfg                 # Optional ISP test router for Phase 3 NAT testing
│   └── servers/                            # Linux provisioning scripts & web/SQL apps
│       ├── client-sousse/                  # XFCE client setup (Phase 2 local / Phase 3 LDAP+NFS)
│       ├── mail-client/                    # Optional Thunderbird client setup for the mail demo
│       ├── srv-mail/                       # Optional Postfix/Dovecot + LDAP mail server setup
│       ├── srv-web/                        # Apache2 VHosts, .htaccess, Frontend & ERP CRUD PHP
│       ├── srv-db1/                        # MySQL 8.4 config, schema (InnoDB/MyISAM/MEMORY) & grants
│       └── srv-db2/                        # Optional MySQL 8.4 GTID Read-Only Replica setup
└── documentation/
    ├── CONCEPTION-TECHNIQUE.md             # Architecture Sousse, hypothèses et points à confirmer
    ├── PROJECT-TODO.md                     # Suivi des tâches et journal des mémos
    ├── PROJECT-DOCUMENTATION.md            # Complete step-by-step plain-English build guide
    ├── VM-SETTINGS-GUIDE.md                # Deep-dive VMware .vmx, ubridge & OS configuration
    ├── PROFESSOR-QA-GUIDE.md               # Oral defense Q&A + live practical challenges
    ├── CAHIER-DES-CHARGES.md               # Formal technical specification (French)
    └── CAHIER-DE-TESTS.md                  # Jury live demonstration runbook (French)
```

---

## 5. Quick Verification Commands

### Cisco Switches & Router (GNS3 Console)
```ios
! On SW-CORE / SW-ACC1 / SW-ACC2:
show vlan-switch brief
show etherchannel summary
show interfaces trunk
show spanning-tree vlan 10

! On RT-SOUSSE:
show ip interface brief
show ip dhcp binding
show ip access-lists ACL-VLAN-USERS
show ip access-lists ACL-PROTECT-SERVEURS
```

### Role-Based Access Proof (`user-sousse` vs. `admin-sousse`)
```bash
# From user-sousse (VLAN 10 — 172.16.0.11):
curl -I http://portail.sousse.byzacia.tn/             # 200 OK (Frontend allowed)
curl -I http://portail.sousse.byzacia.tn/catalogue    # 302 Redirect (.htaccess)
curl -I http://erp.sousse.byzacia.tn/                 # 403 Forbidden (.htaccess IP block)
ssh -o ConnectTimeout=2 admin@172.16.0.194            # Dropped by RT-SOUSSE ACL-VLAN-USERS
nc -zv -w 2 172.16.0.195 3306                         # Dropped by RT-SOUSSE ACL-VLAN-USERS

# From admin-sousse (VLAN 99 — 172.16.0.230):
curl -I http://erp.sousse.byzacia.tn/                 # 200 OK (Full ERP CRUD access)
ssh admin@172.16.0.194 "sudo apache2ctl -S"           # Allowed (VLAN 99 SSH)
mysql -h 172.16.0.195 -u gestion -p byzacia           # Allowed (ALL PRIVILEGES from VLAN 99)
```

---

## 6. Context & Academic Credits

Developed as part of the **Integrated Systems & Networks Engineering Project (*Projet Intégré Systèmes et Réseaux* — 2026–2027)**:
* **Multi-Site Architecture:** Atlas Telecom ISP Core (OSPF) interconnecting **Tunis** (IPv6, Primary BIND9/DNS64 & OpenLDAP), **Sousse** (IPv4, Apache2/PHP & MySQL 8.4), **Sfax** (IPv4, Prometheus/Grafana & Secondary DNS), and **Bizerte** (IPv6, NFSv4/FTP & Replica OpenLDAP).
