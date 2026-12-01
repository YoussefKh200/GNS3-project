# Byzacia Agro (Sousse Site) — Complete Step-by-Step Project Guide

Welcome to the complete guide for the **Sousse Regional Branch** of **Byzacia Agro**.  
This document explains **every single device we built, why it works that way, the exact commands used to configure it, and the exact commands used to verify it**—all in plain, simple English so anyone can understand or present it with confidence.

---

## 1. The Big Picture — What Are We Building?

**Byzacia Agro** is a Tunisian olive-oil company with **4 regional sites** connected through an Internet Service Provider (**Atlas Telecom**, the FAI):

| Student | Site | IP Version | Internal Network | Public Block | Main Services Hosted |
|---|---|---|---|---|---|
| Student 1 (Anas) | **Atlas Telecom (FAI)** | IPv4 Core | 5 routers (`R1`–`R5`, OSPF) | `203.0.113.0/24` | Routes public traffic between all sites + Internet |
| Student 2 (Ala) | **Tunis (HQ)** | IPv6 only | `2001:DB8:A::/48` | `203.0.113.0/28` | Primary DNS (`BIND9` + DNS64) & Master `OpenLDAP` |
| **Student 3 (You)** | **Sousse (Branch)** | **IPv4 only** | **`172.16.0.0/22`** | **`203.0.113.16/28`** | **Web Server (`Apache2 + PHP`) + Database (`MySQL 8.4` SGBD)** |
| Student 4 (Youssef) | **Sfax (Factory)** | IPv4 only | `172.16.4.0/22` | `203.0.113.32/28` | Monitoring (`Prometheus` + `Grafana`) & Secondary DNS |
| Student 5 (Adem) | **Bizerte (Logistics)** | IPv6 only | `2001:DB8:B::/48` | `203.0.113.48/28` | Shared Files (`NFSv4` + `FTP`) & Replica `OpenLDAP` |

### Why are there two Validation phases?
1. **Validation 2 (Week 6 — 50% of final grade):** Tests **Sousse on its own (intra-site)**. Workstations in `VLAN 10` (`user-sousse`) and `VLAN 99` (`admin-sousse`) automatically receive IPs via DHCP from `RT-SOUSSE`, pass through router ACL firewall rules, and access the Web (`srv-web`) & Database (`srv-sgbd`) servers in `VLAN 30` **by domain name**—all running inside GNS3 + VMware **Host-Only** mode.
2. **Validation 3 (January 2027 — Final Exam):** Connects Sousse's WAN port (`Gi0/0`) via a GNS3 UDP tunnel to the FAI router `R2` (`203.0.113.133/30`), enabling **NAT/PAT**, public service access across IPv4/IPv6 sites, Sfax Prometheus monitoring, and Tunis DNS/LDAP login.

---

## 2. Clean 8-Device Topology & Role of Every Machine

### 2.1 Architecture Diagram

```mermaid
flowchart TD
    FAI["FAI Router R2 (203.0.113.133/30)<br/>Connected in Phase 3 via UDP Tunnel"]
    RT["RT-SOUSSE (Cisco c7200 Router)<br/>Gi0/0 = WAN (203.0.113.134/30)<br/>Gi1/0 = 802.1Q Trunk (.10, .20, .30, .99)"]
    CORE["SW-CORE (Cisco c3725 Multilayer Switch)<br/>Spanning Tree Root Bridge (Priority 4096)"]
    ACC1["SW-ACC1 (Cisco c3725 Access Switch)<br/>Office Switch (Users & Admin)"]
    ACC2["SW-ACC2 (Cisco c3725 Access Switch)<br/>Server Room Switch (VLAN 30)"]

    USER["user-sousse (Debian 12 XFCE VM)<br/>VLAN 10 — DHCP (172.16.0.11)<br/>Frontend Access ONLY"]
    ADMIN["admin-sousse (Debian 12 XFCE VM)<br/>VLAN 99 — DHCP (172.16.0.230)<br/>Full Admin Access (ERP, SQL, SSH)"]
    WEB["srv-web (Debian 12 Server VM)<br/>VLAN 30 — Static 172.16.0.194<br/>Apache2 + mod_php"]
    SGBD["srv-sgbd (Debian 12 Server VM)<br/>VLAN 30 — Static 172.16.0.195<br/>MySQL 8.4 LTS"]

    FAI -.->|"Gi0/0"| RT
    RT ---|"Gi1/0 ↔ Fa1/0 (Trunk)"| CORE
    CORE ===|"Po1 (2 cables: Fa1/1, Fa1/2)"| ACC1
    CORE ===|"Po2 (2 cables: Fa1/3, Fa1/4)"| ACC2
    ACC1 ===|"Po3 (2 cables: Fa1/3, Fa1/4)"| ACC2

    ACC1 ---|"Fa1/5 (VLAN 10)"| USER
    ACC1 ---|"Fa1/8 (VLAN 99)"| ADMIN
    ACC2 ---|"Fa1/5 (VLAN 30)"| WEB
    ACC2 ---|"Fa1/6 (VLAN 30)"| SGBD
```

### 2.2 What Each of the 8 Devices Does (In Plain English)

1. **`RT-SOUSSE` (Cisco Router):** The "brain" and **only firewall** of Sousse. It routes traffic between VLANs (*Router-on-a-Stick*), hands out DHCP IP addresses, enforces Cisco ACL security rules, and translates private IPs to public IPs (NAT/PAT).
2. **`SW-CORE` (Core Switch):** Connects the whole local network up to `RT-SOUSSE` and acts as the **Spanning Tree Root Bridge** for the redundant switch triangle.
3. **`SW-ACC1` (Office Switch — Left):** Plugs in **both** human workstations (`user-sousse` and `admin-sousse`) on the same physical switch, separated into two isolated VLANs (`VLAN 10` vs `VLAN 99`).
4. **`SW-ACC2` (Server Switch — Right):** Plugs in **both** backend servers (`srv-web` and `srv-sgbd`) on the same switch inside **`VLAN 30 SERVEURS`**.
5. **`user-sousse` (Employee Desktop VM — `SW-ACC1 Fa1/5`, `VLAN 10`):**
   - Represents a regular salesperson (`172.16.0.11/25`).
   - **Allowed:** Browsing the public olive-oil Frontend (`http://portail.sousse.byzacia.tn/`), filtering batches, viewing traceability certificates, and using the export packaging simulator. Zero admin links are shown on its screen.
   - **Blocked:** Typing `http://erp.sousse.byzacia.tn/` returns **`403 Forbidden`**, and `RT-SOUSSE` ACLs drop all SSH (`22`), direct MySQL (`3306`), and `VLAN 99` packets.
6. **`admin-sousse` (Administrator Desktop VM — `SW-ACC1 Fa1/8`, `VLAN 99`):**
   - Represents the IT Administrator (`172.16.0.230/28`).
   - **Allowed:** Full access to **everything**—Frontend (with an automatic top **Admin IT Ribbon**), ERP Backend (`http://erp.sousse.byzacia.tn/` to Create/Update/Delete olive-oil lots), Web SQL Console (`/sql.php`), SSH (`22`) into all servers/switches/router, and direct MySQL (`3306`) queries on `srv-sgbd`.
7. **`srv-web` (Web Server VM — `SW-ACC2 Fa1/5`, `VLAN 30`, `172.16.0.194`):**
   - Runs **Apache2 + embedded `mod_php`** (no `php-fpm`). Hosts both websites (`portail.sousse.byzacia.tn` and `erp.sousse.byzacia.tn`) and queries `srv-sgbd` over `VLAN 30`.
8. **`srv-sgbd` (Database Server VM — `SW-ACC2 Fa1/6`, `VLAN 30`, `172.16.0.195`):**
   - Runs **Oracle MySQL 8.4 LTS**. Stores all olive-oil batches (`InnoDB` ACID), client orders (`InnoDB` with `FOREIGN KEY`), visit logs (`MyISAM`), and KPI cache (`MEMORY`). Isolated on its own VM so regular employees can never touch the database directly.

### 2.3 Where to Open Consoles (GNS3 vs. VMware Workstation)
- **For Cisco Network Gear (`RT-SOUSSE`, `SW-CORE`, `SW-ACC1`, `SW-ACC2`):** Right-click the icon inside **GNS3** → click **Console**.
- **For the 4 VMs (`user-sousse`, `admin-sousse`, `srv-web`, `srv-sgbd`):** Because they are real VMware virtual machines (configured with `headless: false`), open the **VMware Workstation** window on your Windows taskbar—all 4 machines appear as tabs (`client-sousse`, `admin-sousse`, `srv-web`, `srv-db1`).
- **Host-Only Rule:** All 4 VMs use `VMnet2`–`VMnet5` in **Host-Only** mode with VMware's local DHCP **unchecked**, forcing 100% of traffic through GNS3.

---

## 3. IP Addressing Plan (VLSM & Public Block)

### 3.1 Private Addressing — How `172.16.0.0/22` Is Sliced (VLSM)
Sousse owns `172.16.0.0/22` (**1,024 addresses**). Using **VLSM**, we slice from largest department to smallest with zero overlap:

| VLAN | Name | Needed Hosts | Chosen Subnet & Mask | Usable Size | Router Gateway (`RT-SOUSSE`) | Usable Range | How IPs Are Assigned |
|---|---|---|---|---|---|---|---|
| **10** | `COMMERCIAL` | 100 | `172.16.0.0/25` (`255.255.255.128`) | 126 hosts | `172.16.0.1` (`Gi1/0.10`) | `.1` – `.126` | **DHCP** (`.1–.10` excluded → `user-sousse = .11`) |
| **20** | `DIRECTION` | 50 | `172.16.0.128/26` (`255.255.255.192`) | 62 hosts | `172.16.0.129` (`Gi1/0.20`) | `.129` – `.190` | **DHCP** (`.129–.138` excluded, pool `.139+`) |
| **30** | `SERVEURS` | 20 | `172.16.0.192/27` (`255.255.255.224`) | 30 hosts | `172.16.0.193` (`Gi1/0.30`) | `.193` – `.222` | **Static** (`.194` `srv-web`, `.195` `srv-sgbd`) |
| **99** | `ADMIN-IT` | 10 | `172.16.0.224/28` (`255.255.255.240`) | 14 hosts | `172.16.0.225` (`Gi1/0.99`) | `.225` – `.238` | **Switches `.227–.229` + DHCP `.230+`** (`admin-sousse = .230`) |
| **999** | `UNUSED-NATIVE` | 0 | *No IP subnet* | — | `Gi1/0.999` (no IP) | — | Security "parking lot" for native trunk & disabled ports |

### 3.2 WAN Link & Public `/28` Block (Used in Phase 3)
1. **WAN point-to-point link (`203.0.113.132/30`):** `203.0.113.133` = FAI `R2` · `203.0.113.134` = `RT-SOUSSE Gi0/0`.
2. **Public `/28` block (`203.0.113.16/28`, usable `.17`–`.30`):**
   - **`203.0.113.17` (PAT / Overload):** Shared exit IP for workstations (`user-sousse`, `admin-sousse`, etc.).
   - **`203.0.113.18` (Static NAT):** Mapped 1-to-1 to **`srv-web` (`172.16.0.194`)**.
   - **`203.0.113.19` (Static NAT):** Mapped 1-to-1 to **`srv-sgbd` (`172.16.0.195`)** (for Sfax DBA `.36` & Prometheus `.34`).

---

## 4. Layer 2 Switching — Step-by-Step Commands (`SW-CORE`, `SW-ACC1`, `SW-ACC2`)

Our 3 switches use Cisco `c3725` with a **16-port switch module (`NM-16ESW`, ports `Fa1/0` to `Fa1/15`)**, `16 MB disk0:` flash (to store `vlan.dat`), and `no ip routing` so they operate purely at Layer 2.

### Step 4.1 — Create the VLANs (Run on All 3 Switches)
On `NM-16ESW`, VLANs are created in EXEC mode (`#`) inside `vlan database`:
```ios
enable
vlan database
vtp transparent
vlan 10 name COMMERCIAL
vlan 20 name DIRECTION
vlan 30 name SERVEURS
vlan 99 name ADMIN-IT
vlan 999 name UNUSED-NATIVE
exit
```
**Command to verify VLANs:**
```ios
show vlan-switch brief
```

### Step 4.2 — Disable L3 Routing & Set Spanning Tree Root Priority
Connecting 3 switches in a triangle creates a loop. **Spanning Tree (STP)** prevents broadcast storms by making **`SW-CORE` the Primary Root (`4096`)** and **`SW-ACC2` the Backup Root (`8192`)**:

**On `SW-CORE`:**
```ios
conf t
hostname SW-CORE
no ip routing
spanning-tree vlan 10 priority 4096
spanning-tree vlan 20 priority 4096
spanning-tree vlan 30 priority 4096
spanning-tree vlan 99 priority 4096
```
**On `SW-ACC2`:**
```ios
conf t
hostname SW-ACC2
no ip routing
spanning-tree vlan 10 priority 8192
spanning-tree vlan 20 priority 8192
spanning-tree vlan 30 priority 8192
spanning-tree vlan 99 priority 8192
```
**Command to verify Spanning Tree Root:**
```ios
show spanning-tree vlan 10
```
*(On `SW-CORE`, it displays **`This bridge is the root`**.)*

### Step 4.3 — Configure Trunk to Router & EtherChannel Bundles (`Po1`, `Po2`, `Po3`)
Each switch-to-switch connection bundles **2 physical cables** into one logical **Port-channel** (`mode on`) for double speed (`200 Mbps`) and instant failover, carrying VLANs `10, 20, 30, 99` with native VLAN `999`:

**On `SW-CORE` (`Fa1/0` Trunk to Router + `Po1` to `SW-ACC1` + `Po2` to `SW-ACC2`):**
```ios
interface Port-channel1
 switchport trunk encapsulation dot1q
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,30,99
 switchport mode trunk
!
interface Port-channel2
 switchport trunk encapsulation dot1q
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,30,99
 switchport mode trunk
!
interface FastEthernet1/0
 description TRUNK_VERS_RT-SOUSSE_Gi1/0
 switchport trunk encapsulation dot1q
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,30,99
 switchport mode trunk
 duplex full
 speed 100
 no shutdown
!
interface range FastEthernet1/1 - 2
 switchport trunk encapsulation dot1q
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,30,99
 switchport mode trunk
 duplex full
 speed 100
 channel-group 1 mode on
 no shutdown
!
interface range FastEthernet1/3 - 4
 switchport trunk encapsulation dot1q
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,30,99
 switchport mode trunk
 duplex full
 speed 100
 channel-group 2 mode on
 no shutdown
```
*(Likewise, `SW-ACC1` bundles `Fa1/1–2` into `Po1` and `Fa1/3–4` into `Po3`, while `SW-ACC2` bundles `Fa1/1–2` into `Po2` and `Fa1/3–4` into `Po3`.)*

**Commands to verify EtherChannels & Trunks:**
```ios
show etherchannel summary
show interfaces trunk
```
*(Look for **`Po1(SU) Fa1/1(P) Fa1/2(P)`** — `SU` means Layer-2 Up, `P` means bundled in Port-channel!)*

### Step 4.4 — Configure Access Ports (`PortFast`) & Shut Down Unused Ports
- **`SW-ACC1` (User & Admin Access Ports on the Same Switch):**
  ```ios
  ! Fa1/5 = user-sousse VM (VLAN 10 COMMERCIAL — Frontend only)
  interface range FastEthernet1/5 - 6
   description ACCES_USER_VLAN10_COMMERCIAL
   switchport mode access
   switchport access vlan 10
   duplex full
   speed 100
   spanning-tree portfast
   no shutdown
  !
  ! Fa1/7 = VLAN 20 DIRECTION access port
  interface FastEthernet1/7
   description ACCES_VLAN20_DIRECTION
   switchport mode access
   switchport access vlan 20
   duplex full
   speed 100
   spanning-tree portfast
   no shutdown
  !
  ! Fa1/8 = admin-sousse VM (VLAN 99 ADMIN-IT — Full Access!)
  interface FastEthernet1/8
   description ACCES_ADMIN_VM_VLAN99_ADMIN-IT
   switchport mode access
   switchport access vlan 99
   duplex full
   speed 100
   spanning-tree portfast
   no shutdown
  !
  ! Park and disable unused ports
  interface range FastEthernet1/9 - 15
   switchport access vlan 999
   shutdown
  ```
- **`SW-ACC2` (Web & SGBD Server Access Ports on the Same Switch):**
  ```ios
  ! Fa1/5 = srv-web (172.16.0.194) | Fa1/6 = srv-sgbd (172.16.0.195)
  interface range FastEthernet1/5 - 7
   description ACCES_VLAN30_SERVEURS
   switchport mode access
   switchport access vlan 30
   duplex full
   speed 100
   spanning-tree portfast
   no shutdown
  !
  interface range FastEthernet1/8 - 9
   switchport mode access
   switchport access vlan 99
   duplex full
   speed 100
   spanning-tree portfast
   no shutdown
  !
  interface range FastEthernet1/10 - 15
   switchport access vlan 999
   shutdown
  !
  end
  write memory
  ```

---

## 5. Layer 3 Router — Step-by-Step Commands (`RT-SOUSSE`)

> **Tip — How to view the Router's full configuration or command history:**
> - `show running-config` (or `sh run`) → displays the entire active configuration (press `Space` to scroll page by page).
> - `show startup-config` → displays the saved configuration in NVRAM.
> - `show history` → displays the recent commands you typed in this session.

### Step 5.1 — Router-on-a-Stick (Inter-VLAN Sub-Interfaces on `Gi1/0`)
Splits one Gigabit cable (`Gi1/0`) into virtual gateways for each VLAN:
```ios
conf t
hostname RT-SOUSSE
ip cef
no ip domain-lookup
ip domain-name sousse.byzacia.tn
!
interface GigabitEthernet1/0
 no ip address
 duplex full
 speed 100
 no shutdown
!
interface GigabitEthernet1/0.10
 encapsulation dot1Q 10
 ip address 172.16.0.1 255.255.255.128
 ip access-group ACL-VLAN-USERS in
 ip nat inside
!
interface GigabitEthernet1/0.20
 encapsulation dot1Q 20
 ip address 172.16.0.129 255.255.255.192
 ip access-group ACL-VLAN-USERS in
 ip nat inside
!
interface GigabitEthernet1/0.30
 encapsulation dot1Q 30
 ip address 172.16.0.193 255.255.255.224
 ip access-group ACL-PROTECT-SERVEURS out
 ip nat inside
!
interface GigabitEthernet1/0.99
 encapsulation dot1Q 99
 ip address 172.16.0.225 255.255.255.240
 ip nat inside
!
interface GigabitEthernet1/0.999
 encapsulation dot1Q 999 native
 no ip address
```
**Command to verify Router interfaces:**
```ios
show ip interface brief
```

### Step 5.2 — DHCPv4 Server on `RT-SOUSSE`
Excludes gateway/switch IPs and creates dynamic pools for `VLAN 10`, `20`, and `99`:
```ios
ip dhcp excluded-address 172.16.0.1 172.16.0.10
ip dhcp excluded-address 172.16.0.129 172.16.0.138
ip dhcp excluded-address 172.16.0.225 172.16.0.229
!
ip dhcp pool VLAN10-COMMERCIAL
 network 172.16.0.0 255.255.255.128
 default-router 172.16.0.1
 dns-server 203.0.113.5 203.0.113.35
 domain-name sousse.byzacia.tn
!
ip dhcp pool VLAN20-DIRECTION
 network 172.16.0.128 255.255.255.192
 default-router 172.16.0.129
 dns-server 203.0.113.5 203.0.113.35
 domain-name sousse.byzacia.tn
!
ip dhcp pool VLAN99-ADMIN
 network 172.16.0.224 255.255.255.240
 default-router 172.16.0.225
 dns-server 203.0.113.5 203.0.113.35
 domain-name sousse.byzacia.tn
```
**Commands to verify DHCP leases (`172.16.0.11` for `user-sousse` & `172.16.0.230` for `admin-sousse`):**
```ios
! On RT-SOUSSE:
show ip dhcp binding
show ip dhcp pool
```
```bash
# Inside user-sousse or admin-sousse Terminal:
ip -4 addr show ens33
ip route
```

### Step 5.3 — WAN Interface, Static Default Route, Static NAT & PAT (`overload`)
Servers get fixed 1-to-1 public IPs (`.18`, `.19`), while all workstations share `.17` via **PAT**:
```ios
interface GigabitEthernet0/0
 description WAN_VERS_FAI_R2
 ip address 203.0.113.134 255.255.255.252
 ip access-group DENY_PRIVATE_IP in
 ip access-group DENY_PRIVATE_IP out
 ip nat outside
 no cdp enable
 no shutdown
!
! Default Static Route to FAI Router R2
ip route 0.0.0.0 0.0.0.0 203.0.113.133
!
! 1-to-1 Static NAT for Web & SGBD Servers
ip nat inside source static 172.16.0.194 203.0.113.18
ip nat inside source static 172.16.0.195 203.0.113.19
ip nat inside source static 172.16.0.196 203.0.113.20
!
! PAT (overload) on 203.0.113.17 for all other machines in 172.16.0.0/22
ip access-list standard NAT-OUT
 deny   172.16.0.194
 deny   172.16.0.195
 deny   172.16.0.196
 permit 172.16.0.0 0.0.3.255
!
ip nat pool SOUSSE-PAT 203.0.113.17 203.0.113.17 netmask 255.255.255.240
ip nat inside source list NAT-OUT pool SOUSSE-PAT overload
```
**Commands to verify Routing & NAT/PAT:**
```ios
show ip route
show ip nat translations
show ip nat statistics
```

### Step 5.4 — Firewall Filtering ACLs & SSHv2 Security (Zero Host Firewalls!)
Per project rules, Linux firewalls (`ufw`/`iptables`/`nftables`) are completely disabled—100% of network packet filtering happens on `RT-SOUSSE`:

1. **Mandatory WAN RFC 1918 Filter (`DENY_PRIVATE_IP` on `Gi0/0 in` & `out`):**
   ```ios
   ip access-list extended DENY_PRIVATE_IP
    deny   ip 10.0.0.0 0.255.255.255 any
    deny   ip 172.16.0.0 0.15.255.255 any
    deny   ip 192.168.0.0 0.0.255.255 any
    permit ip any any
   ```
2. **Employee VLAN Filter (`ACL-VLAN-USERS` on `Gi1/0.10 in` & `Gi1/0.20 in`):**
   Blocks SSH (`22`), MySQL (`3306`), and `VLAN 99` (`admin-sousse`), while allowing DHCP, DNS (`53`), Web (`80/443`), LDAP (`389`), NFSv4 (`2049`), and Passive FTP (`21`, `40000–40100`):
   ```ios
   ip access-list extended ACL-VLAN-USERS
    permit udp any eq bootpc any eq bootps
    permit tcp any 172.16.0.224 0.0.0.15 established
    permit icmp any 172.16.0.224 0.0.0.15 echo-reply
    deny   tcp any any eq 22
    deny   tcp any any eq 3306
    deny   ip any 172.16.0.224 0.0.0.15
    permit udp any any eq domain
    permit tcp any any eq domain
    permit tcp any any eq www
    permit tcp any any eq 443
    permit tcp any any eq 389
    permit tcp any any eq 2049
    permit tcp any any eq ftp
    permit tcp any any range 40000 40100
    permit icmp any any echo
    permit icmp any any echo-reply
    deny   ip any any
   ```
3. **Server Protection Filter (`ACL-PROTECT-SERVEURS` on `Gi1/0.30 out`):**
   Allows HTTP/HTTPS (`80/443`) to `srv-web` (`.194`) for everyone, while restricting SSH (`22`) and MySQL (`3306`) strictly to **`VLAN 99` (`admin-sousse`)** and Sfax DBA (`203.0.113.36`):
   ```ios
   ip access-list extended ACL-PROTECT-SERVEURS
    permit tcp any 172.16.0.192 0.0.0.31 established
    permit udp any eq domain 172.16.0.192 0.0.0.31
    permit udp any eq ntp 172.16.0.192 0.0.0.31
    permit icmp any 172.16.0.192 0.0.0.31 echo-reply
    permit tcp 172.16.0.224 0.0.0.15 172.16.0.192 0.0.0.31 eq 22
    deny   tcp any 172.16.0.192 0.0.0.31 eq 22
    permit tcp any host 172.16.0.194 eq www
    permit tcp any host 172.16.0.194 eq 443
    permit tcp 172.16.0.224 0.0.0.15 172.16.0.192 0.0.0.31 eq 3306
    permit tcp host 203.0.113.36 host 172.16.0.195 eq 3306
    deny   tcp any 172.16.0.192 0.0.0.31 eq 3306
    permit tcp host 203.0.113.34 172.16.0.192 0.0.0.31 eq 9100
    permit tcp host 203.0.113.34 host 172.16.0.194 eq 9117
    permit tcp host 203.0.113.34 host 172.16.0.195 eq 9104
    permit tcp host 203.0.113.34 host 172.16.0.196 eq 9104
    permit icmp any 172.16.0.192 0.0.0.31 echo
    deny   ip any any
   ```
4. **SSHv2 Restricted to `VLAN 99` (`ACL-VTY-ADMIN`):**
   ```ios
   username admin privilege 15 secret ByzaciaAdmin#2026
   crypto key generate rsa general-keys modulus 2048
   ip ssh version 2
   ip access-list standard ACL-VTY-ADMIN
    permit 172.16.0.224 0.0.0.15
    deny   any log
   line vty 0 4
    access-class ACL-VTY-ADMIN in
    login local
    transport input ssh
   end
   write memory
   ```
**Commands to test & show ACL match counters (`(X matches)`):**
```bash
# On user-sousse (VLAN 10 — 172.16.0.11) Terminal:
curl -I http://portail.sousse.byzacia.tn/       # ALLOWED (+1 permit www)
ssh -o ConnectTimeout=3 admin@172.16.0.194      # BLOCKED (+1 deny eq 22)
nc -zv -w 3 172.16.0.195 3306                   # BLOCKED (+1 deny eq 3306)
ping -c 1 -W 1 172.16.0.230                     # BLOCKED (+1 deny VLAN 99)
```
```ios
! On RT-SOUSSE:
show ip access-lists ACL-VLAN-USERS
show ip access-lists ACL-PROTECT-SERVEURS
```

---

## 6. Servers & Workstations — Step-by-Step Commands

### Step 6.1 — Database Server (`srv-sgbd` — `172.16.0.195/27`, VMware Tab `srv-db1`)

#### A. Static IP Configuration (`/etc/netplan/01-byzacia.yaml`)
```yaml
network:
  version: 2
  renderer: networkd
  ethernets:
    ens33:
      dhcp4: false
      addresses: [172.16.0.195/27]
      routes:
        - to: default
          via: 172.16.0.193
      nameservers:
        search: [sousse.byzacia.tn, byzacia.tn]
        addresses: [203.0.113.5, 203.0.113.35]
```

#### B. Oracle MySQL 8.4 LTS Configuration (`/etc/mysql/mysql.conf.d/99-byzacia-source.cnf`)
```ini
[mysqld]
bind-address             = 0.0.0.0
default-storage-engine   = InnoDB
server-id                = 195
log_bin                  = mysql-bin
binlog_format            = ROW
gtid_mode                = ON
enforce_gtid_consistency = ON
skip-name-resolve        = ON
```

#### C. Database Schema, Per-Table Engines (`InnoDB`, `MyISAM`, `MEMORY`) & `'user'@'host'` Grants
```sql
CREATE DATABASE IF NOT EXISTS byzacia CHARACTER SET utf8mb4;
USE byzacia;

-- 1. InnoDB (ACID transactional tables + FOREIGN KEY integrity)
CREATE TABLE lots_huile (
    id INT AUTO_INCREMENT PRIMARY KEY,
    code_lot VARCHAR(32) NOT NULL UNIQUE,
    variete VARCHAR(64) NOT NULL,
    acidite DECIMAL(4,2) NOT NULL,
    volume_litres INT NOT NULL,
    statut ENUM('En cuve', 'Conditionne', 'Expedie') DEFAULT 'En cuve',
    date_production DATE NOT NULL
) ENGINE=InnoDB;

-- 2. MyISAM & MEMORY (demonstrating per-table storage engine selection)
CREATE TABLE journal_visites (id INT AUTO_INCREMENT PRIMARY KEY, page_consultee VARCHAR(128), ip_client VARCHAR(45), date_visite TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=MyISAM;
CREATE TABLE cache_indicateurs (cle VARCHAR(64) PRIMARY KEY, valeur VARCHAR(128)) ENGINE=MEMORY;

-- 3. App account locked STRICTLY to srv-web (172.16.0.194)
CREATE USER 'app_byzacia'@'172.16.0.194' IDENTIFIED BY 'ByzaciaApp_2026!';
GRANT SELECT, INSERT, UPDATE, DELETE ON byzacia.* TO 'app_byzacia'@'172.16.0.194';

-- 4. Same username 'gestion' with 3 DIFFERENT permission levels depending on source IP!
CREATE USER 'gestion'@'172.16.0.224/255.255.255.240' IDENTIFIED BY 'ByzaciaGest_2026!';
GRANT ALL PRIVILEGES ON byzacia.* TO 'gestion'@'172.16.0.224/255.255.255.240';

CREATE USER 'gestion'@'203.0.113.36' IDENTIFIED BY 'ByzaciaGest_2026!';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX ON byzacia.* TO 'gestion'@'203.0.113.36';

CREATE USER 'gestion'@'172.16.0.194' IDENTIFIED BY 'ByzaciaGest_2026!';
GRANT SELECT ON byzacia.* TO 'gestion'@'172.16.0.194';
FLUSH PRIVILEGES;
```

#### D. Commands to Verify `srv-sgbd` in Front of the Jury
```bash
# 1. Show storage engines per table (InnoDB, MyISAM, MEMORY)
sudo mysql -e "SELECT TABLE_NAME, ENGINE FROM information_schema.TABLES WHERE TABLE_SCHEMA='byzacia';"

# 2. Show 'user'@'host' accounts & different grants for 'gestion'
sudo mysql -e "SELECT User, Host FROM mysql.user WHERE User IN ('app_byzacia','gestion');"
sudo mysql -e "SHOW GRANTS FOR 'gestion'@'172.16.0.224/255.255.255.240'; SHOW GRANTS FOR 'gestion'@'172.16.0.194';"

# 3. Prove InnoDB ACID Transaction & ROLLBACK
sudo mysql byzacia -e "
START TRANSACTION;
UPDATE lots_huile SET volume_litres = 0 WHERE code_lot = 'LOT-2026-001';
SELECT code_lot, volume_litres FROM lots_huile WHERE code_lot = 'LOT-2026-001';
ROLLBACK;
SELECT code_lot, volume_litres FROM lots_huile WHERE code_lot = 'LOT-2026-001';
"
```

---

### Step 6.2 — Web Server (`srv-web` — `172.16.0.194/27`, VMware Tab `srv-web`)

#### A. Modular Apache2 + Embedded `mod_php` (No `php-fpm`)
```bash
sudo apt update
sudo apt install -y apache2 apache2-utils libapache2-mod-php php php-mysql openssl \
    prometheus-node-exporter prometheus-apache-exporter

# Dynamically enable modules without recompiling Apache
sudo a2enmod rewrite ssl headers auth_basic authn_file status
```

#### B. Two Name-Based VirtualHosts + Role-Based `.htaccess` Rules
1. **VirtualHost 1 — Public Frontend (`portail.sousse.byzacia.tn` → `/var/www/portail-byzacia`):**
   - **Customer/User View (`user-sousse`, `VLAN 10`):** Displays **only** authorized public features—live harvest KPIs from MySQL, search/status/sort filters, olive-oil batch cards with visual acidity bars, an interactive **Traceability Certificate** modal, and an **Export Packaging & Pallet Simulator**. Zero admin links are shown.
   - **Admin View (`admin-sousse`, `VLAN 99`):** Automatically detects `172.16.0.224/28` and renders a top **Admin IT Ribbon** with direct buttons to ERP CRUD, Web SQL Console (`/sql.php`), and `/direction/`.
   - **`.htaccess` Overrides:** Custom `404`/`403` error pages, `X-Byzacia-Site` response header (`mod_headers`), `/catalogue` `302` redirect to `http://portail.sousse.byzacia.tn/?vue=catalogue#catalogue`, and HTTP Basic Auth (`directeur` / `ByzaciaDir2026`) on `/direction/`.
2. **VirtualHost 2 — Admin ERP Backend & Web SQL (`erp.sousse.byzacia.tn` → `/var/www/erp-byzacia`):**
   - Full PHP/MySQL **CRUD** interface (`index.php`) + browser **SQL Console** (`sql.php`).
   - Protected by `/var/www/erp-byzacia/.htaccess` (`Require ip 172.16.0.224/28 203.0.113.36 127.0.0.1`) so `admin-sousse` gets `200 OK` while `user-sousse` receives a custom **`403 Forbidden`** page (`403-admin.html`).

#### C. Commands to Verify `srv-web` in Front of the Jury
```bash
# 1. Confirm embedded mod_php (php_module) and dynamic modules
sudo apache2ctl -M | grep -E "php|rewrite|ssl|headers|auth_basic"

# 2. Show active Name-Based VirtualHosts on ports 80 and 443
sudo apache2ctl -S

# 3. Show dedicated logs per VirtualHost
sudo tail -n 5 /var/log/apache2/portail_access.log /var/log/apache2/erp_access.log

# 4. Prove 'app_byzacia' has CRUD rights from srv-web, while 'gestion' from srv-web only has SELECT!
mysql -h 172.16.0.195 -u app_byzacia -p'ByzaciaApp_2026!' byzacia -e "SELECT code_lot, statut FROM lots_huile;"
mysql -h 172.16.0.195 -u gestion -p'ByzaciaGest_2026!' byzacia -e "DELETE FROM lots_huile WHERE id=999;"
```

---

### Step 6.3 — Comparing `user-sousse` (`VLAN 10`) vs. `admin-sousse` (`VLAN 99`)

Both desktop VMs are plugged into **`SW-ACC1`**, proving that VLAN segmentation + Cisco ACLs + Apache `.htaccess` enforce strict separation of duties:

| Test / Action | `user-sousse` (`VLAN 10` — `.11`) | `admin-sousse` (`VLAN 99` — `.230`) |
|---|---|---|
| **Open `http://portail.sousse.byzacia.tn/`** | **`200 OK`** — Clean customer Frontend only (zero admin links) | **`200 OK`** — Frontend + top **Admin IT Ribbon** |
| **Open `http://erp.sousse.byzacia.tn/` (ERP CRUD)** | **`403 Forbidden`** (`.htaccess` IP block) | **`200 OK`** — Create / Update / Delete batches |
| **Open `http://erp.sousse.byzacia.tn/sql.php`** | **`403 Forbidden`** | **`200 OK`** — Live Web SQL Console |
| **SSH to `srv-web`, `srv-sgbd`, or `RT-SOUSSE`** | **Blocked** (`ACL-VLAN-USERS` `deny eq 22`) | **Allowed** (`ssh admin@172.16.0.194` / `.195` / `.225`) |
| **Direct MySQL `3306` to `srv-sgbd`** | **Blocked** (`ACL-VLAN-USERS` `deny eq 3306`) | **Allowed** (`ALL PRIVILEGES` as `gestion`) |

---

## 7. Four Packet Journeys (How to Answer Oral Jury Questions)

1. **`user-sousse` (`VLAN 10` `.11`) browses `http://portail.sousse.byzacia.tn/` (`VLAN 30` `.194`):**
   - Frame enters `SW-ACC1 Fa1/5` (`VLAN 10`) → crosses `Po1` → `SW-CORE` → `RT-SOUSSE Gi1/0.10`.
   - Passes `ACL-VLAN-USERS` (`permit tcp any any eq www`) and `ACL-PROTECT-SERVEURS` (`permit tcp any host 172.16.0.194 eq www`) → exits `Gi1/0.30` → `SW-CORE` → `Po2` → `SW-ACC2 Fa1/5` (`srv-web`).
   - `srv-web` queries `srv-sgbd` (`.195`) directly across `SW-ACC2` inside `VLAN 30`, logs the visit in `journal_visites` (`MyISAM`), and returns the customer-only Frontend HTML.
2. **`admin-sousse` (`VLAN 99` `.230`) creates a new Olive-Oil Batch on `http://erp.sousse.byzacia.tn/`:**
   - Enters `SW-ACC1 Fa1/8` (`VLAN 99`) → `RT-SOUSSE Gi1/0.99` → `Gi1/0.30` → `srv-web`.
   - Apache `.htaccess` matches `Require ip 172.16.0.224/28` → PHP inserts the new batch into `srv-sgbd` (`InnoDB`) → refreshing `user-sousse`'s Firefox immediately displays the new batch card on the Frontend!
3. **`user-sousse` (`VLAN 10`) tries SSH (`:22`) or direct MySQL (`:3306`):**
   - Dropped immediately at `RT-SOUSSE Gi1/0.10 in` by `ACL-VLAN-USERS`, incrementing the Cisco ACL `deny` counter!
4. **Workstation or External Partner crosses the WAN (`Gi0/0`) in Phase 3:**
   - Outbound workstation traffic is translated by **PAT (`overload`)** onto `203.0.113.17`. Inbound traffic to `203.0.113.18` (`srv-web`) or `203.0.113.19` (`srv-sgbd`) is translated by **Static NAT** and filtered by `ACL-PROTECT-SERVEURS` before reaching `VLAN 30`.

---

## 8. Master Cheat Sheet (All Credentials & VM Tabs)

| Target | VMware Tab Name | IP Address | Username | Password | Notes |
|---|---|---|---|---|---|
| **`user-sousse` (`VLAN 10`)** | `client-sousse` | `172.16.0.11` *(DHCP)* | `admin` *(or `root`)* | `byzacia2026` | Employee Desktop — Frontend only |
| **`admin-sousse` (`VLAN 99`)** | `admin-sousse` | `172.16.0.230` *(DHCP)* | `admin` *(or `root`)* | `byzacia2026` | Admin Desktop — Full ERP, SQL & SSH |
| **`srv-web` (`VLAN 30`)** | `srv-web` | `172.16.0.194` *(Static)* | `admin` *(or `root`)* | `byzacia2026` | Apache2 + `mod_php` Web Server |
| **`srv-sgbd` (`VLAN 30`)** | `srv-db1` | `172.16.0.195` *(Static)* | `admin` *(or `root`)* | `byzacia2026` | Oracle MySQL 8.4 LTS Server |
| **`RT-SOUSSE` `enable`** | *(GNS3 Console)* | `.1 / .129 / .193 / .225` | — | `ByzaciaRouter#2026` | Type `enable` in router console |
| **`SW-CORE` / `ACC1` / `ACC2` `enable`** | *(GNS3 Console)* | `.227 / .228 / .229` | — | `ByzaciaCore#2026` / `ByzaciaAcc1#2026` / `ByzaciaAcc2#2026` | Use `show vlan-switch brief` |
| **Cisco SSHv2 (`VLAN 99` only)** | — | `.225 / .227–.229` | `admin` | `ByzaciaAdmin#2026` | From `admin-sousse` Terminal |
| **Web `/direction/` `.htaccess`** | — | `portail.../direction/` | `directeur` | `ByzaciaDir2026` | HTTP Basic Auth popup |
| **MySQL App (`srv-sgbd`)** | — | `172.16.0.195:3306` | `app_byzacia` | `ByzaciaApp_2026!` | Accepted **only** from `172.16.0.194` |
| **MySQL Multi-Origin (`srv-sgbd`)** | — | `172.16.0.195:3306` | `gestion` | `ByzaciaGest_2026!` | `VLAN 99` = `ALL` · `.36` = `DML+DDL` · `.194` = `SELECT` |
