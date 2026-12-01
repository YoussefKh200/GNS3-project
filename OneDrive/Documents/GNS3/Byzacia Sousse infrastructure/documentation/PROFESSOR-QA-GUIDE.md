# Ultimate Professor Oral Exam Q&A Guide — Byzacia Agro (Sousse & Group)

This guide contains **every question your professor is likely to ask** during **Validation 2 (Week 6 — 50%)** and **Validation 3 (Final)**—covering **VM settings, Cisco IOS commands, VLSM math, Switching, Routing/ACLs, Apache2/PHP, MySQL 8.4, live hands-on challenges, and the other 4 teammates' sites** (since `livrable.txt` states every student can be questioned on any task in the group!).

For every question, you get:
1. **What to say** (clear, concise, technical answer).
2. **Exact command / file to show on screen** if she says *"Show me!"*.

---

## PART 1 — VMware, GNS3 Bridging & Linux OS Questions

### Q1. *"Show me that all your VMs are strictly in Host-Only mode and have no hidden Internet/NAT card."*
- **Answer:** Each of the 4 VMs has **exactly 1 network adapter (`ens33`)** mapped in VMware to its own dedicated **Host-Only** virtual switch (`VMnet2`, `VMnet3`, `VMnet4`, `VMnet5`), with **VMware's local DHCP unchecked**. None of the VMs use NAT (`VMnet8`) or Bridged (`VMnet0`).
- **Prove it on screen:**
  1. In VMware Workstation: **VM → Settings → Network Adapter** (shows `Custom: VMnet2` / `VMnet3` / `VMnet4` / `VMnet5`) and **Edit → Virtual Network Editor** (shows `Host-only` + `Use local DHCP service` unchecked).
  2. Inside any VM terminal:
     ```bash
     ip link show        # Shows ONLY lo (loopback) and ens33 (1 single NIC!)
     ```

### Q2. *"Why did you put the 4 VMs on 4 different VMnets (`VMnet2`–`VMnet5`) instead of putting them all on `VMnet2`?"*
- **Answer:** In VMware, a `VMnet` is a virtual Layer-2 hub. If all 4 VMs shared `VMnet2`, `user-sousse` and `srv-sgbd` would talk directly inside VMware—**completely bypassing GNS3, our Cisco switches, VLANs, and router ACLs**! Giving each VM its own isolated `VMnet` turns each `VMnet` into a **1-to-1 virtual patch cable** bridged by GNS3 (`ubridge`) into a specific Cisco switch port (`SW-ACC1 Fa1/5`, `SW-ACC1 Fa1/8`, `SW-ACC2 Fa1/5`, `SW-ACC2 Fa1/6`).

### Q3. *"Why did you uncheck 'Use local DHCP service' in VMware Virtual Network Editor?"*
- **Answer:** Because VMware runs its own background DHCP daemon (`vmnetdhcp.exe`). If left enabled, VMware would race against `RT-SOUSSE` and give `user-sousse` a `192.168.x.x` IP instead of our Cisco `172.16.0.11/25` lease! Disabling VMware DHCP guarantees **100% of IPs come from `RT-SOUSSE`**.

### Q4. *"Why is the network card named `ens33` inside Debian, and what virtual hardware model is it?"*
- **Answer:** In the `.vmx` file, `ethernet0.virtualDev = "e1000"` emulates an **Intel PRO/1000 MT Gigabit NIC** (required for reliable raw-frame bridging with GNS3 `ubridge`) attached to virtual **PCI slot `33`**. Debian 12's `systemd-udevd` uses predictable naming: `en` (Ethernet) + `s33` (PCI slot 33) = **`ens33`**.
- **Prove it on screen:**
  ```bash
  lspci | grep -i ethernet     # Shows Intel 82545EM Gigabit Ethernet Controller (e1000)
  ```

### Q5. *"Where is the IP address configured inside your Linux VMs? Why did you disable `cloud-init` and `NetworkManager`?"*
- **Answer:** All 4 VMs use **`Netplan`** (`/etc/netplan/01-byzacia.yaml`) with the **`systemd-networkd`** renderer. We disabled `cloud-init` network generation (`/etc/cloud/cloud.cfg.d/99-disable-network-config.cfg`) so `cloud-init` never resets our static or DHCP config on reboot, and avoided `NetworkManager` so headless servers and desktops use the exact same clean YAML syntax.
- **Prove it on screen:**
  ```bash
  sudo cat /etc/netplan/01-byzacia.yaml
  networkctl status ens33
  ```

### Q6. *"Did you use `ufw`, `iptables`, or `nftables` on `srv-web` or `srv-sgbd` to block `user-sousse`?"*
- **Answer:** **No—zero Linux host firewalls are active!** Per the *Cahier des Charges*, 100% of network packet filtering (`:22` SSH, `:3306` MySQL, `VLAN 99` isolation, RFC 1918 WAN filtering) is enforced on the Cisco router **`RT-SOUSSE`**.
- **Prove it on screen (on `srv-web` or `srv-sgbd`):**
  ```bash
  sudo iptables -L -n -v       # Policy ACCEPT, 0 rules
  which ufw                    # Not even installed
  ```

### Q7. *"Why do `srv-web` and `srv-sgbd` have black text screens while `user-sousse` and `admin-sousse` have graphical desktops?"*
- **Answer:** Production Linux servers run in `multi-user.target` (**CLI only, zero X11/GUI packages**) to minimize RAM usage (`1 GB` on `srv-web`, `1.5 GB` on `srv-sgbd`), boot in seconds, and reduce attack surface. Only human workstations (`user-sousse` and `admin-sousse`) run `graphical.target` (`LightDM` + `XFCE4` + `Firefox ESR`).
- **Prove it on screen:**
  ```bash
  systemctl get-default        # Outputs multi-user.target on servers, graphical.target on clients
  free -h                      # Shows low RAM footprint
  ```

---

## PART 2 — IP Addressing & VLSM Math Questions

### Q8. *"Explain how you divided `172.16.0.0/22` using VLSM. Why in that order, and how did you calculate each subnet mask?"*
- **Answer:** `172.16.0.0/22` gives $2^{32-22} = 1024$ addresses (`172.16.0.0` to `172.16.3.255`). In **VLSM**, you **always sort departments from largest to smallest** so subnet boundaries align cleanly without overlapping:
  1. **`VLAN 10 COMMERCIAL` (needs ~100 hosts):** Smallest power of 2 $\ge 102$ is $2^7 = 128$ (`126` usable) → $32 - 7 =$ **`/25`** (`255.255.255.128`) → **`172.16.0.0/25`** (`.1` to `.126`, broadcast `.127`).
  2. **`VLAN 20 DIRECTION` (needs ~50 hosts):** Next free address is `.128`. Smallest power of 2 $\ge 52$ is $2^6 = 64$ (`62` usable) → $32 - 6 =$ **`/26`** (`255.255.255.192`) → **`172.16.0.128/26`** (`.129` to `.190`, broadcast `.191`).
  3. **`VLAN 30 SERVEURS` (needs ~20 hosts):** Next free address is `.192`. Smallest power of 2 $\ge 22$ is $2^5 = 32$ (`30` usable) → $32 - 5 =$ **`/27`** (`255.255.255.224`) → **`172.16.0.192/27`** (`.193` to `.222`, broadcast `.223`).
  4. **`VLAN 99 ADMIN-IT` (needs ~10 hosts):** Next free address is `.224`. Smallest power of 2 $\ge 12$ is $2^4 = 16$ (`14` usable) → $32 - 4 =$ **`/28`** (`255.255.255.240`) → **`172.16.0.224/28`** (`.225` to `.238`, broadcast `.239`).
  5. Remaining space (`172.16.0.240` – `172.16.3.255`) is cleanly preserved for future expansion!

### Q9. *"How do you calculate a Cisco ACL wildcard mask, for example `0.0.0.31` for `VLAN 30` or `0.0.0.15` for `VLAN 99`?"*
- **Answer:** Subtract the subnet mask from `255.255.255.255`:
  - `VLAN 30` (`/27` = `255.255.255.224`): `255 - 224 = 31` → **`0.0.0.31`**
  - `VLAN 99` (`/28` = `255.255.255.240`): `255 - 240 = 15` → **`0.0.0.15`**
  - Whole Sousse `/22` (`255.255.252.0`): `255 - 252 = 3`, `255 - 0 = 255` → **`0.0.3.255`**

---

## PART 3 — Layer 2 Switching Questions (`SW-CORE`, `SW-ACC1`, `SW-ACC2`)

### Q10. *"Why does `show vlan brief` fail on your switches, and what command do you use instead?"*
- **Answer:** Our switches run Cisco `c3725` with the **`NM-16ESW` EtherSwitch hardware module** (`Fa1/0`–`Fa1/15`), which stores VLANs in `disk0:/vlan.dat` and uses the IOS EtherSwitch command **`show vlan-switch brief`** (and `vlan database` in EXEC mode to create VLANs).
- **Prove it on screen (on any switch):**
  ```ios
  show vlan-switch brief
  ```

### Q11. *"Why did you configure VLAN `999` as the Native VLAN and shut down unused ports into VLAN `999`?"*
- **Answer:** Security best practice against **VLAN Hopping (Double-Tagging)** attacks and unauthorized wall-jack access:
  1. By default, Cisco uses `VLAN 1` as Native VLAN. Moving Native VLAN to an unused dummy VLAN (`999`) with **no IP gateway** (`Gi1/0.999` has `no ip address`) ensures untagged frames on trunks go nowhere.
  2. All unused switch ports (`Fa1/9–15`) are put in `switchport access vlan 999` and `shutdown`.
  3. On trunks, `switchport trunk allowed vlan 10,20,30,99` explicitly prunes `VLAN 1` and `VLAN 999`.
- **Prove it on screen:**
  ```ios
  show interfaces trunk
  ```

### Q12. *"Your 3 switches form a triangle (`SW-CORE`, `SW-ACC1`, `SW-ACC2`). Why doesn't the network crash with a broadcast loop, and which port is blocked?"*
- **Answer:** **Spanning Tree Protocol (STP, IEEE 802.1D)** detects the triangle and puts one side of `Po3` (the direct link between `SW-ACC1` and `SW-ACC2`) into **Blocking (`BLK`)** state while keeping `Po1` (`SW-CORE ↔ SW-ACC1`) and `Po2` (`SW-CORE ↔ SW-ACC2`) **Forwarding (`FWD`)**.
  - We forced **`SW-CORE`** to be Primary Root (`priority 4096`) and **`SW-ACC2`** to be Secondary Root (`priority 8192`) so traffic to `RT-SOUSSE` (`Fa1/0` on `SW-CORE`) always takes the shortest 1-hop path! If `Po1` fails, `Po3` automatically transitions to `FWD`.
- **Prove it on screen:**
  ```ios
  ! On SW-CORE:
  show spanning-tree vlan 10     ! Shows "This bridge is the root" (Priority 4096)
  ! On SW-ACC1:
  show spanning-tree vlan 10     ! Shows Po1 = Root (FWD) and Po3 = Altn BLK!
  ```

### Q13. *"Explain your link aggregation (EtherChannel). What do `(SU)` and `(P)` mean in `show etherchannel summary`, and why `mode on`?"*
- **Answer:** Each inter-switch trunk bundles **2 × 100 Mbps FastEthernet cables** into a single **200 Mbps logical `Port-channel`** (`Po1`, `Po2`, `Po3`), providing both bandwidth aggregation and sub-second hardware link redundancy (STP treats the 2 cables as 1 single logical interface).
  - On Cisco `NM-16ESW` modules in Dynamips, LACP/PAgP negotiation protocols are not supported in hardware, so static **`channel-group X mode on`** is the standard Cisco configuration.
  - **`S`** = Layer-2 (`Switchport`), **`U`** = `In use` (Up), **`P`** = `Port bundled in port-channel`.
- **Prove it on screen:**
  ```ios
  show etherchannel summary
  ```

### Q14. *"Why did you put `spanning-tree portfast` on `Fa1/5` and `Fa1/8`?"*
- **Answer:** Without `PortFast`, a switch port takes **30 seconds** (`15s Listening + 15s Learning`) before forwarding frames when a VM boots—causing Linux DHCP requests to time out! `PortFast` puts end-device access ports into `Forwarding` immediately (never used on trunks!).

---

## PART 4 — Layer 3 Router, DHCP, ACL & NAT Questions (`RT-SOUSSE`)

### Q15. *"How do `user-sousse` (`VLAN 10`) and `admin-sousse` (`VLAN 99`) plug into the SAME switch (`SW-ACC1`) yet get completely different IP subnets and permissions?"*
- **Answer:** `SW-ACC1` is a pure Layer-2 switch (`no ip routing`). Port `Fa1/5` is locked to `VLAN 10`, while `Fa1/8` is locked to `VLAN 99`. They cannot talk directly on `SW-ACC1`! Every packet between VLANs must travel up the 802.1Q Trunk (`Po1 → SW-CORE → RT-SOUSSE Gi1/0`), where **`RT-SOUSSE`** terminates each VLAN on a separate **sub-interface** (*Router-on-a-Stick*: `Gi1/0.10 = 172.16.0.1/25` and `Gi1/0.99 = 172.16.0.225/28`), assigns DHCP from the matching subnet pool, and filters `Gi1/0.10` with `ACL-VLAN-USERS`!
- **Prove it on screen (`RT-SOUSSE`):**
  ```ios
  show ip interface brief
  show ip dhcp binding
  ```

### Q16. *"Explain the difference between `in` and `out` on Cisco ACLs! Why is `ACL-VLAN-USERS` applied `in` on `Gi1/0.10`, while `ACL-PROTECT-SERVEURS` is applied `out` on `Gi1/0.30`?"*
- **Answer:** Think from **inside the router looking at the interface**:
  - **`Gi1/0.10 in` (`ACL-VLAN-USERS`):** Inspects packets **entering** the router from `VLAN 10`. Dropping unauthorized SSH (`:22`), MySQL (`:3306`), or `VLAN 99` traffic right at the ingress sub-interface saves the router from even routing the packet!
  - **`Gi1/0.30 out` (`ACL-PROTECT-SERVEURS`):** Inspects packets **leaving** the router **toward `VLAN 30` (`srv-web` & `srv-sgbd`)**, no matter whether they came from `VLAN 10`, `VLAN 20`, `VLAN 99`, or **from another site across the WAN (`Gi0/0`)**! That single `out` ACL protects `VLAN 30` from the entire world.
- **Prove it on screen (`RT-SOUSSE`):**
  ```ios
  show ip access-lists ACL-VLAN-USERS
  show ip access-lists ACL-PROTECT-SERVEURS
  ```

### Q17. *"What does the `established` keyword do at the top of `ACL-PROTECT-SERVEURS` and `ACL-VLAN-USERS`?"*
- **Answer:** Standard Cisco Extended ACLs are **stateless** (unlike a stateful firewall, they check each direction separately). For example, `admin-sousse` (`VLAN 99`) is allowed to initiate TCP connections to `user-sousse` (`VLAN 10`), and `srv-web` (`VLAN 30`) can initiate outbound connections. `permit tcp any ... established` checks the TCP `ACK` or `RST` flags—allowing **return reply packets** of already-opened sessions while blocking anyone in `VLAN 10` from sending a brand-new `SYN` packet into `VLAN 99`!

### Q18. *"Explain Static NAT vs. PAT (`overload`) on `RT-SOUSSE` for Phase 3."*
- **Answer:**
  - **Static NAT (`1-to-1` bidirectional):** Maps `172.16.0.194 ↔ 203.0.113.18` (`srv-web`) and `172.16.0.195 ↔ 203.0.113.19` (`srv-sgbd`) so external users (Tunis, Sfax, Bizerte) can initiate incoming connections to our servers' public IPs.
  - **PAT / NAT Overload (`Many-to-1` outbound):** Maps all regular client PCs (`172.16.0.0/22` excluding `.194–.196` via `NAT-OUT` ACL) onto a single public IP **`203.0.113.17`**, differentiating simultaneous sessions by TCP/UDP source port numbers!
  - **`DENY_PRIVATE_IP` on `Gi0/0 in/out`:** Ensures zero un-NATed private RFC 1918 packets (`10/8`, `172.16/12`, `192.168/16`) ever leak onto the FAI backbone (note: on Cisco IOS `out`, NAT translates inside local → inside global **before** the outbound ACL is checked, or public IPs pass `permit ip any any`!).

---

## PART 5 — Apache2, PHP & `.htaccess` Questions (`srv-web`)

### Q19. *"How can ONE server (`srv-web` = `172.16.0.194`) host TWO completely different websites (`portail.sousse.byzacia.tn` and `erp.sousse.byzacia.tn`) on the same IP and port 80?"*
- **Answer:** Using **Name-Based VirtualHosting**! When Firefox sends an HTTP request to `172.16.0.194:80`, it includes the `Host:` HTTP header (e.g., `Host: portail.sousse.byzacia.tn` vs. `Host: erp.sousse.byzacia.tn`). Apache reads `Host:`, matches `ServerName` / `ServerAlias`, and serves either `/var/www/portail-byzacia` or `/var/www/erp-byzacia`, writing to separate log files (`portail_access.log` vs. `erp_access.log`).
- **Prove it on screen (`srv-web`):**
  ```bash
  sudo apache2ctl -S
  ```

### Q20. *"How is PHP executed by Apache? Why didn't you use `php-fpm`?"*
- **Answer:** As required by the *Cahier des Charges* (classic modular Apache architecture), we installed **`libapache2-mod-php`**, which loads `php_module` (`libphp8.2.so`) **directly inside Apache's process space** (`Server API: Apache 2.0 Handler` with `mpm_prefork`), rather than proxying over FastCGI to an external `php-fpm` daemon.
- **Prove it on screen (`srv-web`):**
  ```bash
  sudo apache2ctl -M | grep php
  ```

### Q21. *"What is `.htaccess`, what directive in the VirtualHost allows it to work, and why is it called 'local configuration without restart'?"*
- **Answer:** `.htaccess` is a per-directory configuration file read by Apache **on every HTTP request** whenever **`AllowOverride All`** is enabled inside `<Directory /var/www/...>` in the VirtualHost config. Any edit to `.htaccess` takes effect **instantly on the very next browser refresh—without `systemctl reload apache2`**!
  - **4 things our `.htaccess` files do live:**
    1. **IP Access Control (`/var/www/erp-byzacia/.htaccess`):** `Require ip 172.16.0.224/28 203.0.113.36 127.0.0.1` + `ErrorDocument 403 /403-admin.html` (blocks `user-sousse` with `403`, allows `admin-sousse`).
    2. **HTTP 302 Redirect (`/var/www/portail-byzacia/.htaccess`):** `Redirect 302 /catalogue http://portail.sousse.byzacia.tn/?vue=catalogue#catalogue`.
    3. **Custom HTTP Header (`mod_headers`):** `Header set X-Byzacia-Site "Sousse-Frontend"`.
    4. **HTTP Basic Auth (`/var/www/portail-byzacia/direction/.htaccess`):** Protects `/direction/` with `/etc/apache2/.htpasswd-direction` (`directeur` / `ByzaciaDir2026`).
- **Prove all 4 on screen (from `admin-sousse` or `user-sousse`):**
  ```bash
  curl -I http://portail.sousse.byzacia.tn/catalogue
  curl -I http://portail.sousse.byzacia.tn/direction/
  curl -I -u directeur:ByzaciaDir2026 http://portail.sousse.byzacia.tn/direction/
  ```

### Q22. *"How did you protect your PHP CRUD & Search forms against SQL Injection and XSS?"*
- **Answer:**
  - **Against SQL Injection:** Every `SELECT` filter, `INSERT`, `UPDATE`, and `DELETE` uses **MySQLi Prepared Statements** (`$conn->prepare("INSERT INTO lots_huile ... VALUES (?,?,?,?,?)")` + `$stmt->bind_param(...)`), separating SQL code from user data!
  - **Against Cross-Site Scripting (XSS):** Every database value printed into HTML is escaped with `htmlspecialchars(...)`.

---

## PART 6 — MySQL 8.4 SGBD Questions (`srv-sgbd`)

### Q23. *"Compare the 3 storage engines (`InnoDB`, `MyISAM`, `MEMORY`) in your `byzacia` database. Why did you choose each one?"*
- **Answer:** MySQL lets you choose the storage engine **per table**:
  1. **`InnoDB` (`lots_huile`, `commandes_clients`):** Supports **ACID transactions** (`START TRANSACTION`, `COMMIT`, `ROLLBACK`), **row-level locking**, crash recovery, and **`FOREIGN KEY` constraints** (`ON DELETE RESTRICT` prevents deleting an olive-oil batch that already has client orders!). Essential for critical business data.
  2. **`MyISAM` (`journal_visites`):** Non-transactional, table-level locking, no foreign keys, very small disk footprint for fast append-only audit/visit logs where rollbacks aren't needed.
  3. **`MEMORY` (`cache_indicateurs`):** Stores rows **100% in RAM** (table structure persists on disk, data clears on MySQL restart)—ideal for ultra-fast temporary KPI caches.
- **Prove it on screen (`srv-sgbd`):**
  ```bash
  sudo mysql -e "SELECT TABLE_NAME, ENGINE FROM information_schema.TABLES WHERE TABLE_SCHEMA='byzacia';"
  ```

### Q24. *"Explain MySQL's `'user'@'host'` security model and show me how the SAME user `'gestion'` has different rights depending on which machine connects!"*
- **Answer:** Unlike most systems, MySQL identifies an account by **both username AND source IP/subnet** (`'user'@'host'`). Even with a stolen password, `'app_byzacia'@'172.16.0.194'` **cannot** log in from anywhere except `srv-web`! And we created **3 distinct `'gestion'` accounts**:
  1. `'gestion'@'172.16.0.224/255.255.255.240'` (`VLAN 99` `admin-sousse`) → **`ALL PRIVILEGES`** (full admin).
  2. `'gestion'@'203.0.113.36'` (Sfax DBA in Phase 3) → **`SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX`**.
  3. `'gestion'@'172.16.0.194'` (`srv-web`) → **`SELECT` only** (read-only! `DELETE` or `INSERT` is rejected!).
- **Prove it live in 10 seconds:**
  ```bash
  # 1. On srv-web (.194) -> DENIED on DELETE!
  mysql -h 172.16.0.195 -u gestion -p'ByzaciaGest_2026!' byzacia -e "DELETE FROM lots_huile WHERE id=999;"
  # Output: ERROR 1142 (42000): DELETE command denied to user 'gestion'@'172.16.0.194'

  # 2. On admin-sousse (.230) -> ALLOWED!
  mysql -h 172.16.0.195 -u gestion -p'ByzaciaGest_2026!' byzacia -e "DELETE FROM lots_huile WHERE id=999;"
  # Output: Query OK, 0 rows affected (Allowed!)
  ```

---

## PART 7 — 5 Classic "Live Challenge" Tasks Professors Ask During Defense

1. **Challenge 1: *"Cut one of the two cables between `SW-CORE` and `SW-ACC1` right now—does `user-sousse` lose connection?"***
   - Right-click one pink cable of `Po1` in GNS3 → **Suspend** (or Delete). Refresh `http://portail.sousse.byzacia.tn/` on `user-sousse`: **instant `200 OK`, zero packet loss** because the second member of `Po1` keeps carrying traffic! Run `show etherchannel summary` to show 1 `(P)` up and 1 `(D)` down.
2. **Challenge 2: *"Add a custom HTTP header or redirect in `.htaccess` WITHOUT restarting Apache!"***
   - On `srv-web`: `sudo nano /var/www/portail-byzacia/.htaccess` → change `Sousse-Frontend` to `Sousse-Live-Jury` → save (`Ctrl+O`, `Enter`, `Ctrl+X`) → **do NOT reload Apache** → run `curl -I http://portail.sousse.byzacia.tn/` from `user-sousse` → immediately shows `X-Byzacia-Site: Sousse-Live-Jury`!
3. **Challenge 3: *"Make the router ACL `deny` counter increase live in front of me!"***
   - On `RT-SOUSSE`: run `show ip access-lists ACL-VLAN-USERS` and read out the current `(X matches)` on `40 deny tcp any any eq 22`.
   - On `user-sousse`: run `ssh -o ConnectTimeout=2 admin@172.16.0.194`.
   - On `RT-SOUSSE`: re-run `show ip access-lists ACL-VLAN-USERS` → the `deny` counter jumped up!
4. **Challenge 4: *"Create an olive-oil batch as Admin and prove it's stored in `srv-sgbd` and visible to the User!"***
   - On `admin-sousse` (`http://erp.sousse.byzacia.tn/`): add `LOT-JURY-2026` (`Chemlali`, `0.22%`, `2500 L`).
   - On `srv-sgbd`: run `sudo mysql byzacia -e "SELECT * FROM lots_huile WHERE code_lot='LOT-JURY-2026';"` (proves it's in MySQL on `.195`, not hardcoded in PHP!).
   - On `user-sousse` (`http://portail.sousse.byzacia.tn/`): hit `F5` → `LOT-JURY-2026` appears on the public Frontend!
5. **Challenge 5: *"Try to delete `LOT-2026-001` and explain why MySQL refuses!"***
   - Click **Supprimer** on `LOT-2026-001` in the ERP (or run `DELETE FROM lots_huile WHERE id=1;`): `InnoDB` blocks it (`Cannot delete or update a parent row: a foreign key constraint fails`) because `commandes_clients` references `lot_id = 1` (`ON DELETE RESTRICT`)—proving relational integrity!

---

## PART 8 — Questions About Your Teammates' Sites (`livrable.txt` Group Rule!)

Because `livrable.txt` warns: *"Chaque membre doit connaître la totalité du travail réalisé par le groupe : il peut être questionné sur n’importe quelle tâche, y compris celles du FAI ou d’un autre site"*, keep these 4 answers ready:

1. **FAI — Atlas Telecom (Student 1 — Anas):**
   - **How many routers & why?** For $N = 4$ client sites, the formula is **$R = N + 1 = 5$ routers** (`R1` Tunis, `R2` Sousse, `R3` Sfax, `R4` Bizerte, and `R5` Border/Internet Gateway) connected in a **full mesh** ($\frac{5 \times 4}{2} = 10$ point-to-point `/30` links) running **OSPF Area 0** so if any core link fails, OSPF dynamically recalculates shortest paths via Dijkstra's SPF algorithm.
   - **How does FAI route to Sousse without running OSPF with us?** `R2` has a **static route** `ip route 203.0.113.16 255.255.255.240 203.0.113.134` pointing to `RT-SOUSSE`, redistributed into OSPF (`redistribute static subnets`), while `RT-SOUSSE` has a default static route `0.0.0.0/0 → 203.0.113.133`.
2. **Tunis — HQ (Student 2 — Ala, IPv6-only `2001:DB8:A::/48`, Public `203.0.113.0/28`):**
   - Hosts **Primary DNS (`BIND9` at `203.0.113.5`)** with forward zone (`byzacia.tn` + delegated/sub-records) and reverse zone (`113.0.203.in-addr.arpa` / `ip6.arpa`), plus **Master `OpenLDAP` (`203.0.113.6`, base `dc=byzacia,dc=tn`)** for centralized company user accounts.
   - **How does IPv6-only Tunis reach IPv4-only Sousse (`203.0.113.18`) in Phase 3?** Tunis uses **`DNS64` + `NAT64` (`Tayga` / Cisco NAT64)**: `DNS64` synthesizes an IPv6 `AAAA` record using `64:ff9b::203.0.113.18`, and `NAT64` translates IPv6 packets to IPv4 on the public FAI!
3. **Sfax — Production & Monitoring (Student 4 — Youssef, IPv4-only `172.16.4.0/22`, Public `203.0.113.32/28`):**
   - Hosts **`Prometheus` + `Grafana` (`203.0.113.34`)** and **Secondary DNS (`203.0.113.35`, zone transfer `AXFR/IXFR` slave of Tunis)**.
   - **How does Sfax monitor our Sousse servers?** Prometheus scrapes HTTP `/metrics` endpoints exposed by our systemd services on `srv-web` (`:9100` Node Exporter + `:9117` Apache Exporter) and `srv-sgbd` (`:9100` Node Exporter + `:9104` MySQLd Exporter), explicitly permitted for `host 203.0.113.34` in `ACL-PROTECT-SERVEURS`! Stopping `apache2` or `mysql` triggers `up == 0` alert rules.
4. **Bizerte — Logistics (Student 5 — Adem, IPv6-only `2001:DB8:B::/48`, Public `203.0.113.48/28`):**
   - Hosts **Shared Storage (`NFSv4` port `2049` + Passive `FTP` `vsftpd` ports `21` & `40000–40100` at `203.0.113.51`)** and **Replica `OpenLDAP` (`syncrepl` consumer)**.
   - Anonymous FTP is disabled (`anonymous_enable=NO`), users log in with their **LDAP credentials**, and `NFSv4` exports (`/etc/exports`) restrict mounting strictly to authorized Byzacia subnets while preserving LDAP `UID/GID` ownership via `idmapd` (`Domain = byzacia.tn`).
