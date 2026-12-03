# Project Memo & Session Log — Byzacia Agro (Site de Sousse)

**Last Updated:** 2026-12-03  
**Current State:** **9-NODE TOPOLOGY + BONUS MAIL SERVER (`srv-mail`) DEPLOYED & LIVE!**  
**Workspace Repo:** `c:\Users\youss\OneDrive\Documents\GNS3\Byzacia Sousse infrastructure`  
**Active GNS3 Library Project:** `C:\Users\youss\GNS3\projects\Byzacia Sousse infrastructure\Byzacia Sousse infrastructure.gns3` (`project_id: 4c92a5e0-8b14-4d2c-9f31-7a60e1202603`)  
**VMware VMs Directory:** `C:\Users\youss\GNS3\vms\Byzacia-Sousse\` *(all 5 VMs in Host-Only mode on `VMnet1`–`VMnet5`, `headless: false` so all 5 tabs appear inside VMware Workstation)*  

---

## 1. Deployed Infrastructure Inventory (4 VMware Host-Only VMs)

| Node Name | Switch & Port | VLAN & IP | Role & Access Level |
|---|---|---|---|
| **`RT-SOUSSE`** | `Gi0/0` WAN · `Gi1/0` Trunk | `.1`, `.129`, `.193`, `.225` · WAN `203.0.113.134/30` | Router-on-a-Stick, DHCPv4, `ACL-VLAN-USERS`, `ACL-PROTECT-SERVEURS`, `DENY_PRIVATE_IP`, Static NAT (`.18`, `.19`) + PAT (`.17`) |
| **`SW-CORE`** | `Fa1/0` Trunk · `Po1` (`Fa1/1–2`) · `Po2` (`Fa1/3–4`) | `Vlan99`: `172.16.0.227/28` | STP Primary Root (`Priority 4096`) |
| **`SW-ACC1`** | `Po1` · `Po3` · `Fa1/5` (`VLAN 10`) · `Fa1/8` (`VLAN 99`) | `Vlan99`: `172.16.0.228/28` | **Client & Admin Switch** — links BOTH `user-sousse` and `admin-sousse` |
| **`SW-ACC2`** | `Po2` · `Po3` · `Fa1/5` (`VLAN 30`) · `Fa1/6` (`VLAN 30`) | `Vlan99`: `172.16.0.229/28` | **Servers Switch** — links BOTH `srv-web` and `srv-sgbd` |
| **`user-sousse`** | **`SW-ACC1 : Fa1/5`** (Host-Only) | **`VLAN 10` — DHCP (`172.16.0.11/25`)** | **Employee VM (XFCE GUI)** — **Frontend ONLY** (`portail.sousse.byzacia.tn`). Blocked (`403` / ACL) from ERP Admin CRUD, Web SQL Console, SSH (`22`), MySQL (`3306`), and `VLAN 99`. |
| **`admin-sousse`** | **`SW-ACC1 : Fa1/8`** (Host-Only) | **`VLAN 99` — DHCP (`172.16.0.230/28`)** | **Administrator VM (XFCE GUI)** — **Full Access to Everything**: Frontend + Admin ERP CRUD (`erp.sousse.byzacia.tn`) + Web SQL Console (`erp.sousse.byzacia.tn/sql.php`) + SSH (`22`) to all servers/router/switches + direct MySQL (`3306`). |
| **`srv-web`** | **`SW-ACC2 : Fa1/5`** (Host-Only) | **`VLAN 30` — Static `172.16.0.194/27`** | **Web VM** (`Apache2 + mod_php`, Frontend `portail.sousse.byzacia.tn` + `.htaccess` Admin-restricted Backend `erp.sousse.byzacia.tn` + `:9100/:9117` exporters) |
| **`srv-sgbd`** | **`SW-ACC2 : Fa1/6`** (`VMnet4`) | **`VLAN 30` — Static `172.16.0.195/27`** | **SGBD VM** (`MySQL 8.4 LTS`, `InnoDB` ACID + `MyISAM`/`MEMORY` tables, `'user'@'host'` grants, `:9100/:9104` exporters) |
| **`srv-mail`** | **`SW-ACC2 : Fa1/10`** (`VMnet1`) | **`VLAN 30` — Static `172.16.0.197/27`** | **Bonus Mail VM** (`Postfix + Dovecot`, `IMAPS :993`, `POP3S :995`, `Submission :587 STARTTLS`, `phase2` local & `phase3` OpenLDAP modes) |

---

## 2. Credentials Reference

| Target | Username | Password | Notes |
|---|---|---|---|
| **All 4 Debian 12 VMs (`user-sousse`, `admin-sousse`, `srv-web`, `srv-sgbd`)** | `admin` *(or `root`)* | `byzacia2026` | Passwordless `sudo` enabled |
| **Router `RT-SOUSSE` `enable`** | — | `ByzaciaRouter#2026` | Privileged EXEC mode (`#`) |
| **Switches `SW-CORE` / `SW-ACC1` / `SW-ACC2` `enable`** | — | `ByzaciaCore#2026` / `ByzaciaAcc1#2026` / `ByzaciaAcc2#2026` | Use `show vlan-switch brief` on `NM-16ESW` |
| **Cisco SSHv2 (`VLAN 99` `admin-sousse` only)** | `admin` | `ByzaciaAdmin#2026` | Restricted by `ACL-VTY-ADMIN` |
| **Apache `/direction/` `.htaccess` Basic Auth** | `directeur` | `ByzaciaDir2026` | `http://portail.sousse.byzacia.tn/direction/` |
| **MySQL CRUD App (`srv-sgbd`)** | `app_byzacia` | `ByzaciaApp_2026!` | Allowed **only** from `172.16.0.194` (`srv-web`) |
| **MySQL Admin / Multi-Origin (`srv-sgbd`)** | `gestion` | `ByzaciaGest_2026!` | `VLAN 99` (`admin-sousse`) = `ALL` · `203.0.113.36` = `DML+DDL` · `172.16.0.194` = `SELECT` |
| **Mailboxes Phase 2 (`srv-mail`)** | `commercial@byzacia.tn` / `admin@byzacia.tn` / `direction@byzacia.tn` | `ByzaciaMail2026!` | `mail.sousse.byzacia.tn` (`IMAPS :993` SSL/TLS, `SMTP :587` STARTTLS) |
