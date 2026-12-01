# Virtual Machines Deep-Dive Guide — Every Setting & Why It Was Chosen

This document covers **every hardware, VMware Workstation, GNS3 integration, Linux networking, and system configuration detail** across your **4 virtual machines**, specifically designed so you can answer **any deep technical question** from your professor during the oral defense.

---

## 1. Master Comparison Table (All 4 VMs at a Glance)

All 4 VMs are stored outside OneDrive (to prevent file-locking corruption) inside **`C:\Users\youss\GNS3\vms\Byzacia-Sousse\`** and run on **VMware Workstation `17.6.1`** (`virtualHW.version = "16"`).

| Setting / Parameter | `user-sousse` | `admin-sousse` | `srv-web` | `srv-sgbd` |
|---|---|---|---|---|
| **VMware Folder & `.vmx`** | `client-sousse\client-sousse.vmx` | `admin-sousse\admin-sousse.vmx` | `srv-web\srv-web.vmx` | `srv-db1\srv-db1.vmx` |
| **VMware Tab Title** | `Byzacia-Sousse - client-sousse` | `Byzacia-Sousse - admin-sousse (VLAN 99)` | `Byzacia-Sousse - srv-web` | `Byzacia-Sousse - srv-db1` |
| **Operating System** | Debian 12 (Bookworm) 64-bit | Debian 12 (Bookworm) 64-bit | Debian 12 (Bookworm) 64-bit | Debian 12 (Bookworm) 64-bit |
| **Linux Kernel** | `6.1.0-amd64` | `6.1.0-amd64` | `6.1.0-amd64` | `6.1.0-amd64` |
| **Interface Mode (`systemd`)** | **GUI** (`graphical.target` — XFCE4 + LightDM) | **GUI** (`graphical.target` — XFCE4 + LightDM) | **CLI Only** (`multi-user.target` — No GUI) | **CLI Only** (`multi-user.target` — No GUI) |
| **vCPUs (`numvcpus`)** | **2 vCPUs** | **2 vCPUs** | **1 vCPU** | **1 vCPU** |
| **RAM (`memsize`)** | **2048 MB (2.0 GB)** | **1536 MB (1.5 GB)** | **1024 MB (1.0 GB)** | **1536 MB (1.5 GB)** |
| **Virtual Disk (`sata0:0`)** | **20 GB** Sparse SATA (`~3.9 GB` used) | **20 GB** Sparse SATA (`~3.9 GB` used) | **12 GB** Sparse SATA (`~2.1 GB` used) | **15 GB** Sparse SATA (`~2.5 GB` used) |
| **NIC Model (`virtualDev`)** | **Intel PRO/1000 MT (`e1000`)** | **Intel PRO/1000 MT (`e1000`)** | **Intel PRO/1000 MT (`e1000`)** | **Intel PRO/1000 MT (`e1000`)** |
| **Linux NIC Name** | `ens33` (PCI Slot `33`) | `ens33` (PCI Slot `33`) | `ens33` (PCI Slot `33`) | `ens33` (PCI Slot `33`) |
| **MAC Address** | `00:0c:29:af:4f:7f` | `00:0c:29:66:7e:5f` | `00:0c:29:10:26:b1` | `00:0c:29:21:70:13` |
| **VMware Network Mode** | Custom → **`VMnet2` (Host-Only)** | Custom → **`VMnet5` (Host-Only)** | Custom → **`VMnet3` (Host-Only)** | Custom → **`VMnet4` (Host-Only)** |
| **VMware Local DHCP** | **Disabled (Unchecked)** | **Disabled (Unchecked)** | **Disabled (Unchecked)** | **Disabled (Unchecked)** |
| **GNS3 Switch & Port** | **`SW-ACC1` → `Fa1/5`** | **`SW-ACC1` → `Fa1/8`** | **`SW-ACC2` → `Fa1/5`** | **`SW-ACC2` → `Fa1/6`** |
| **VLAN** | **`VLAN 10` (`COMMERCIAL`)** | **`VLAN 99` (`ADMIN-IT`)** | **`VLAN 30` (`SERVEURS`)** | **`VLAN 30` (`SERVEURS`)** |
| **IP Assignment Method** | **DHCP** (from `RT-SOUSSE`) | **DHCP** (from `RT-SOUSSE`) | **Static** (`Netplan`) | **Static** (`Netplan`) |
| **IPv4 Address & Mask** | **`172.16.0.11/25`** (`255.255.255.128`) | **`172.16.0.230/28`** (`255.255.255.240`) | **`172.16.0.194/27`** (`255.255.255.224`) | **`172.16.0.195/27`** (`255.255.255.224`) |
| **Default Gateway** | **`172.16.0.1`** (`Gi1/0.10`) | **`172.16.0.225`** (`Gi1/0.99`) | **`172.16.0.193`** (`Gi1/0.30`) | **`172.16.0.193`** (`Gi1/0.30`) |
| **Configured DNS** | `203.0.113.5`, `203.0.113.35` | `203.0.113.5`, `203.0.113.35` | `203.0.113.5`, `203.0.113.35` | `203.0.113.5`, `203.0.113.35` |
| **Linux Host Firewall** | **None** (`ufw`/`iptables` disabled) | **None** (`ufw`/`iptables` disabled) | **None** (`ufw`/`iptables` disabled) | **None** (`ufw`/`iptables` disabled) |

> **Total RAM footprint of all 4 VMs combined:** `2.0 + 1.5 + 1.0 + 1.5 = 6.0 GB RAM` — deliberately sized so all 4 VMs + 4 Cisco IOS routers/switches run smoothly together on a single laptop without swapping!

---

## 2. VMware Virtual Network Editor & GNS3 Bridging (Crucial Jury Topic!)

### 2.1 How VMware Virtual Network Editor Is Configured
In VMware Workstation (**Edit → Virtual Network Editor**):
- **`VMnet2`**, **`VMnet3`**, **`VMnet4`**, and **`VMnet5`** are all set to **Host-only** (*"Connect VMs internally in a private network"*).
- **"Use local DHCP service to distribute IP address to VMs" is UNCHECKED** on all four `VMnet` switches!
  - **Why?** If VMware's built-in DHCP server were left checked, VMware would hand out random `192.168.x.x` addresses to `user-sousse` and `admin-sousse` faster than your Cisco router `RT-SOUSSE` could answer! Unchecking it guarantees that **100% of DHCP leases come from `RT-SOUSSE`** (`172.16.0.11` and `172.16.0.230`).
- **Why 4 separate `VMnet` switches (`VMnet2`–`VMnet5`) instead of putting all 4 VMs on the same `VMnet`?**
  - If two VMs shared the same `VMnet` inside VMware, they would talk directly to each other inside VMware **bypassing GNS3, bypassing your Cisco switches, and bypassing VLAN isolation**!
  - Giving **each VM its own dedicated `VMnet`** (`VMnet2`, `VMnet3`, `VMnet4`, `VMnet5`) acts like **4 separate physical Ethernet cables**: GNS3's packet bridge (`ubridge.exe`) captures every raw Ethernet frame on `VMnetX` and injects it straight into the exact Cisco switch port (`SW-ACC1 Fa1/5`, `SW-ACC1 Fa1/8`, `SW-ACC2 Fa1/5`, `SW-ACC2 Fa1/6`).

### 2.2 Detailed `.vmx` Hardware Settings Explained
Every `.vmx` file shares these exact virtual hardware choices:
1. **`ethernet0.virtualDev = "e1000"` (Intel PRO/1000 MT Gigabit Adapter):**
   - Chosen because both **GNS3 `ubridge`** and the **Linux kernel (`e1000` driver)** support it natively out-of-the-box without needing extra kernel drivers, and GNS3 requires `e1000` when hijacking/bridging `VMnet` adapters.
2. **`ethernet0.pciSlotNumber = "33"` → Why Linux calls the interface `ens33`:**
   - Debian 12 uses *Predictable Network Interface Names* (`systemd-udevd`). PCI slot `33` in VMware maps to **hotplug slot 33** inside the virtual PCI bridge, so `udev` names the card **`ens33`** (`en` = Ethernet, `s33` = PCI slot 33) on all 4 VMs!
3. **`sata0:0` Sparse Monolithic `.vmdk` Disks:**
   - "Sparse" (Thin-Provisioned) means a **20 GB** virtual disk only consumes **~3.9 GB** on your real Windows SSD, growing only as files are written.
   - Desktop VMs (`user-sousse`, `admin-sousse`) get **20 GB** + **2 vCPUs** because XFCE4 + Firefox ESR need graphical CPU threads and browser cache space.
   - `srv-web` gets **1 vCPU / 1 GB RAM / 12 GB disk** (Apache2 + `mod_php` is very lightweight).
   - `srv-sgbd` gets **1 vCPU / 1.5 GB RAM / 15 GB disk** (extra 512 MB RAM for MySQL 8.4's `InnoDB` Buffer Pool + binary logs on disk).
4. **GNS3 VMware Node Properties (`Byzacia Sousse infrastructure.gns3`):**
   - `adapters: 1` (**Strictly 1 NIC per VM** — no hidden NAT or Bridged second card, respecting the official *Cahier des Charges* rule!).
   - `use_any_adapter: true` & `headless: false` (so all 4 VMs appear as tabs in VMware Workstation).
   - `on_close: "power_off"` (closing the GNS3 project cleanly stops all 4 VMs).

---

## 3. Inside Each VM — Exact OS & Service Settings

### 3.1 Common Linux Foundation (All 4 VMs)
- **Base Image:** Official **Debian 12 (Bookworm) Generic Cloud / Minimal** provisioned cleanly via `NoCloud` `seed.iso` (`sata0:1`, disconnected after initial provisioning).
- **Accounts:**
  - `admin` / `byzacia2026` (member of `sudo` with `/etc/sudoers.d/90-cloud-init-users` passwordless `sudo`).
  - `root` / `byzacia2026`.
- **Why `cloud-init` & `NetworkManager` are disabled for networking:**
  - `/etc/cloud/cloud.cfg.d/99-disable-network-config.cfg` contains `network: {config: disabled}` so `cloud-init` never overwrites our network settings on reboot.
  - Networking on all 4 VMs is managed cleanly by **`Netplan` (`/etc/netplan/01-byzacia.yaml`, `chmod 600`)** backed by **`systemd-networkd`**.
- **Zero Host Firewalls:**
  - `ufw`, `nftables`, and `iptables` rules are **not used** on any VM—100% of packet filtering is performed by Cisco ACLs on `RT-SOUSSE` (`DENY_PRIVATE_IP`, `ACL-VLAN-USERS`, `ACL-PROTECT-SERVEURS`, `ACL-VTY-ADMIN`), as required by the grading rubric.

---

### 3.2 `user-sousse` — Employee Desktop VM (`VLAN 10`)
- **Netplan Config (`/etc/netplan/01-byzacia.yaml`):**
  ```yaml
  network:
    version: 2
    renderer: networkd
    ethernets:
      ens33:
        dhcp4: true
        dhcp-identifier: mac
  ```
  - **Why `dhcp-identifier: mac`?** By default, `systemd-networkd` sends a long RFC 4361 DUID client identifier instead of the MAC address; setting `dhcp-identifier: mac` ensures Cisco IOS `RT-SOUSSE` sees the clean VMware MAC (`00:0c:29:af:4f:7f`) in `show ip dhcp binding` and always assigns **`172.16.0.11/25`**.
  - **DHCP Retry Drop-in (`/etc/systemd/network/`):** Configured with `[DHCPv4] MaxAttempts=infinity` so if `user-sousse` boots faster than the Cisco switches finish booting, it keeps requesting DHCP automatically until `SW-ACC1` comes up.
- **Desktop & Browser Tuning (`/etc/firefox-esr/policies/policies.json`):**
  - **Desktop:** `xfce4` + `lightdm` + `open-vm-tools-desktop` (enables automatic screen resizing & smooth mouse integration inside VMware).
  - **Firefox ESR Enterprise Policies:**
    - `"Homepage": "http://portail.sousse.byzacia.tn/"`
    - `"network.manage-offline-status": false` → Prevents Firefox from entering *"Work Offline (`NS_ERROR_OFFLINE`)"* mode when running inside an isolated Host-Only GNS3 lab without public Internet!
    - `"dom.security.https_only_mode": false` → Allows testing both HTTP (`:80`) and HTTPS (`:443`) VirtualHosts freely.
    - `"network.dns.disableIPv6": true` → Since Sousse is an **IPv4-only** site (`172.16.0.0/22`), Firefox immediately queries IPv4 `A` records without wasting timeouts on `AAAA` lookups.
- **Phase 2 vs. Phase 3 Switcher (`/home/admin/servers/client-sousse/setup-client-sousse.sh`):**
  - **`phase2` (Active now for Week 6 Validation 2):** Resolves Sousse domain names (`portail.sousse.byzacia.tn`, `erp.sousse.byzacia.tn`) locally while isolated intra-site.
  - **`phase3` (Ready for Jan 2027 Final Validation):** Removes temporary `/etc/hosts` entries so all DNS goes to Tunis/Sfax `BIND9` (`203.0.113.5` / `.35`), enables **OpenLDAP login (`nslcd` + `libnss-ldapd` + `libpam-ldapd` + `pam_mkhomedir`)** against `ldap://203.0.113.6` (`dc=byzacia,dc=tn`), and configures **NFSv4 (`Domain = byzacia.tn` in `/etc/idmapd.conf`)** + `lftp`/`filezilla` for Bizerte (`203.0.113.51`).

---

### 3.3 `admin-sousse` — IT Administrator Desktop VM (`VLAN 99`)
- **Cloned & Customized from Desktop Template, Placed on `VMnet5` → `SW-ACC1 Fa1/8` (`VLAN 99`):**
  - Uses the exact same `dhcp4: true` + `dhcp-identifier: mac` Netplan config (`MAC 00:0c:29:66:7e:5f`).
  - Because `SW-ACC1 Fa1/8` is untagged in **`VLAN 99`**, `RT-SOUSSE` (`Gi1/0.99`) matches its request to `ip dhcp pool VLAN99-ADMIN` (`172.16.0.224/28`). Since `.225–.229` are excluded (`RT-SOUSSE = .225`, `SW-CORE = .227`, `SW-ACC1 = .228`, `SW-ACC2 = .229`), `admin-sousse` receives the very first available admin lease: **`172.16.0.230/28`**.
- **Admin Toolset Installed:**
  - `firefox-esr` (accesses ERP CRUD `http://erp.sousse.byzacia.tn/` and Web SQL Console `/sql.php`, allowed by `.htaccess` `Require ip 172.16.0.224/28`).
  - `openssh-client` (`ssh` to `172.16.0.194`, `.195`, `.225`, `.227–.229`, allowed by `ACL-PROTECT-SERVEURS` & `ACL-VTY-ADMIN`).
  - `default-mysql-client` (`mysql -h 172.16.0.195 -u gestion ...`, allowed on port `3306` from `VLAN 99`).
  - `dnsutils` (`dig`, `nslookup`), `netcat-openbsd` (`nc`), `curl`.

---

### 3.4 `srv-web` — Apache2 + PHP Web Server VM (`VLAN 30`)
- **Static Netplan Config (`/etc/netplan/01-byzacia.yaml`):**
  ```yaml
  network:
    version: 2
    renderer: networkd
    ethernets:
      ens33:
        dhcp4: false
        addresses: [172.16.0.194/27]
        routes:
          - to: default
            via: 172.16.0.193
        nameservers:
          search: [sousse.byzacia.tn, byzacia.tn]
          addresses: [203.0.113.5, 203.0.113.35]
  ```
- **Web Stack Details:**
  - **Packages:** `apache2`, `apache2-utils`, `libapache2-mod-php` (PHP 8.2 embedded in Apache MPM Prefork — **no `php-fpm`**), `php-mysql`, `openssl`.
  - **Enabled Dynamic Modules (`a2enmod`):** `php8.2`, `rewrite`, `ssl`, `headers`, `auth_basic`, `authn_file`, `status`.
  - **Security Hardening (`/etc/apache2/conf-available/security.conf`):** `ServerTokens Prod` & `ServerSignature Off` (hides Apache/Debian version banners from attackers).
  - **TLS Certificate (`/etc/ssl/byzacia/byzacia.crt` & `.key`):** 2048-bit RSA X.509 certificate valid 730 days with `subjectAltName` covering `portail.sousse.byzacia.tn`, `www.byzacia.tn`, `erp.sousse.byzacia.tn`, `app.byzacia.tn`, `172.16.0.194`, and `203.0.113.18`.
  - **VirtualHosts (`/etc/apache2/sites-enabled/`):**
    - `portail-byzacia.conf` → `/var/www/portail-byzacia` (`*:80` & `*:443`, `AllowOverride All`, logs `portail_access.log` & `portail_error.log`).
    - `erp-byzacia.conf` → `/var/www/erp-byzacia` (`*:80` & `*:443`, `AllowOverride All`, logs `erp_access.log` & `erp_error.log`).
  - **Monitoring Agents (for Sfax `203.0.113.34`):**
    - `prometheus-node-exporter` listening on TCP **`:9100`** (CPU, RAM, disk, network metrics).
    - `prometheus-apache-exporter` listening on TCP **`:9117`** (requests/sec, Apache workers).

---

### 3.5 `srv-sgbd` — Oracle MySQL 8.4 Database Server VM (`VLAN 30`)
- **Static Netplan Config (`/etc/netplan/01-byzacia.yaml`):**
  - Identical `/27` server subnet (`VLAN 30`) with static IP **`172.16.0.195/27`** and gateway **`172.16.0.193`**.
- **Database Engine Details:**
  - **Why Oracle MySQL 8.4 LTS instead of `apt install default-mysql-server`?**
    - On Debian 12, `default-mysql-server` actually installs **MariaDB 10.11**, whereas your *Cahier des Charges* explicitly requires **MySQL 8**! We installed Oracle's official APT repository (`mysql-apt-config_0.8.40-1_all.deb`) to run genuine **Oracle MySQL 8.4 LTS**.
  - **Custom Config (`/etc/mysql/mysql.conf.d/99-byzacia-source.cnf`):**
    - `bind-address = 0.0.0.0` → Allows TCP `:3306` connections across `VLAN 30` (`srv-web`) and `VLAN 99` (`admin-sousse`).
    - `default-storage-engine = InnoDB` → Enforces ACID transactions & foreign keys by default.
    - `server-id = 195`, `log_bin = mysql-bin`, `binlog_format = ROW`, `gtid_mode = ON`, `enforce_gtid_consistency = ON` → Binary logging & GTID replication ready.
    - **`skip-name-resolve = ON` (Critical detail!):** Tells MySQL **not** to perform slow reverse-DNS lookups on incoming client IPs. This makes connections instant even without external DNS AND ensures `'user'@'172.16.0.194'` IP-based grants match 100% reliably!
  - **Monitoring Agents (for Sfax `203.0.113.34`):**
    - `prometheus-node-exporter` on TCP **`:9100`**.
    - `prometheus-mysqld-exporter` on TCP **`:9104`** (configured via `/etc/prometheus/mysqld_exporter.cnf` using dedicated local MySQL user `'exporter'@'127.0.0.1'`).

---

## 4. Professor "Details of the Details" Oral Q&A Cheat Sheet

1. **Q: *"How do VLAN tags work on the VMs? Did you configure VLAN 10 or VLAN 30 inside Linux?"***
   - **A:** **No!** Inside Linux, `ens33` sends normal **untagged** Ethernet frames—just like a real PC plugged into a wall jack. The Cisco switch port (`SW-ACC1 Fa1/5` `switchport access vlan 10`, `Fa1/8` `vlan 99`, `SW-ACC2 Fa1/5–6` `vlan 30`) tags the frame with **802.1Q** only when it travels across the Trunk links (`Po1`, `Po2`, `Po3`, and `Gi1/0` to `RT-SOUSSE`).
2. **Q: *"Why did `admin-sousse` get `.230` instead of `.226` from DHCP?"***
   - **A:** In `VLAN 99` (`172.16.0.224/28`), we configured `ip dhcp excluded-address 172.16.0.225 172.16.0.229` on `RT-SOUSSE` so the gateway (`.225`) and the 3 switch management SVIs (`SW-CORE = .227`, `SW-ACC1 = .228`, `SW-ACC2 = .229`) never collide with DHCP. Therefore, `.230` is the very first dynamic IP in the pool!
3. **Q: *"Why do `srv-web` and `srv-sgbd` talk to each other without hitting `RT-SOUSSE`'s ACL?"***
   - **A:** Both `srv-web` (`172.16.0.194/27`) and `srv-sgbd` (`172.16.0.195/27`) are in the **same subnet (`VLAN 30`) on the same switch (`SW-ACC2`)**. Layer-2 traffic inside the same VLAN goes straight from `SW-ACC2 Fa1/5` to `Fa1/6` by MAC address without crossing the Layer-3 router. Meanwhile, `user-sousse` (`VLAN 10`) is in a different subnet, so its packets **must** go up to `RT-SOUSSE Gi1/0.10`, where `ACL-VLAN-USERS` blocks port `3306`!
4. **Q: *"Even if a hacker bypassed the router ACL on port 80, why couldn't `user-sousse` open `erp.sousse.byzacia.tn` or log into MySQL?"***
   - **A:** **Defense in depth (3 independent layers):**
     1. **Network Layer (Cisco `RT-SOUSSE`):** `ACL-VLAN-USERS` drops `:22` and `:3306` from `VLAN 10`.
     2. **Web Application Layer (`srv-web` Apache `.htaccess`):** `/var/www/erp-byzacia/.htaccess` enforces `Require ip 172.16.0.224/28 203.0.113.36 127.0.0.1`, returning `403 Forbidden` to `172.16.0.11`.
     3. **Database Layer (`srv-sgbd` MySQL Grants):** MySQL accounts are locked by source host (`'app_byzacia'@'172.16.0.194'`), so MySQL itself rejects logins from any unauthorized IP!
5. **Q: *"How can I prove live on a VM that no Linux firewall is active and that `mod_php` (not `php-fpm`) is used?"***
   - **A:** Run these 3 commands on `srv-web`:
     ```bash
     sudo iptables -L -n              # Shows empty ACCEPT chains (zero Linux firewall rules)
     sudo apache2ctl -M | grep php    # Shows php_module (shared) — embedded mod_php
     systemctl status php*-fpm        # Shows no php-fpm service installed/running
     ```
