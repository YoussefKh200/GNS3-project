# Déploiement des VM Debian 12 sous VMware & Intégration GNS3 (`configs/servers/`)

Ce guide explique comment créer rapidement les **4 machines virtuelles Debian 12** sous **VMware Workstation**, installer leurs services, puis les verrouiller en mode **Host-Only uniquement** dans GNS3 conformément aux règles strictes de validation.

---

## 1. Architecture des dossiers fournis

```text
configs/servers/
├── srv-db1/                 # MySQL 8 Source (172.16.0.195/27 — VLAN 30)
│   ├── 99-byzacia-source.cnf
│   ├── init-byzacia.sql     # InnoDB ACID + MyISAM/MEMORY + comptes 'user'@'host'
│   └── setup-srv-db1.sh
├── srv-db2/                 # MySQL 8 Réplique Lecture Seule (172.16.0.196/27 — VLAN 30)
│   ├── 99-byzacia-replica.cnf
│   └── setup-srv-db2.sh
├── srv-web/                 # Apache2 + mod_php + 2 VirtualHosts + .htaccess + CRUD (172.16.0.194/27)
│   ├── vhost-portail.conf
│   ├── vhost-erp.conf
│   ├── portail/             # portail.sousse.byzacia.tn (+ /direction/ Basic Auth & erreurs 404/403)
│   ├── erp/                 # erp.sousse.byzacia.tn (CRUD complet + lecture réplique srv-db2)
│   └── setup-srv-web.sh
└── client-sousse/           # Poste client Debian 12 XFCE (DHCP VLAN 10 / basculable VLAN 99)
    └── setup-client-sousse.sh
```

---

## 2. Création des réseaux Host-Only dédiés dans VMware

Ouvrez **VMware Workstation → Edit → Virtual Network Editor → Change Settings (Admin)** et créez **4 réseaux Host-Only isolés** en **décochant impérativement** *"Use local DHCP service to distribute IP address to VMs"* sur chacun d'eux :

| Réseau VMware | Type | DHCP local VMware | VM attachée | Port Switch GNS3 | VLAN |
|---|---|---|---|---|---|
| **`VMnet2`** | **Host-only** | **Désactivé** | `client-sousse` | `SW-ACC1 : Fa1/5` | `VLAN 10` (`COMMERCIAL`) |
| **`VMnet3`** | **Host-only** | **Désactivé** | `srv-web` | `SW-ACC2 : Fa1/5` | `VLAN 30` (`SERVEURS`) |
| **`VMnet4`** | **Host-only** | **Désactivé** | `srv-db1` | `SW-ACC2 : Fa1/6` | `VLAN 30` (`SERVEURS`) |
| **`VMnet5`** | **Host-only** | **Désactivé** | `srv-db2` | `SW-ACC2 : Fa1/7` | `VLAN 30` (`SERVEURS`) |

*(Optionnel : `VMnet6` Host-only sans DHCP sur `SW-ACC2 : Fa1/9` si vous souhaitez un 2e client en `VLAN 99`, ou déplacez simplement le câble de `client-sousse` vers `SW-ACC2 : Fa1/9` pour démontrer l'administration SSH/MySQL depuis `VLAN 99` !)*

---

## 3. Méthode rapide d'installation des VM (Gain de temps ×4)

1. **Étape A — Pendant l'installation des paquets uniquement (avant GNS3)** :
   - Installez une VM modèle **Debian 12 netinst** minimale (SSH server + standard utilities, sans bureau) avec sa carte temporairement en NAT pour télécharger les paquets APT, puis créez **3 clones** (`srv-db1`, `srv-db2`, `srv-web`), et une VM **Debian 12 + XFCE** pour `client-sousse`.
   - Copiez le dossier `configs/servers/` dans chaque VM (ex. via `scp -r configs/servers user@IP_VM:/tmp/`), puis lancez la phase `install` :
     - Sur **`srv-db1`** : `sudo bash /tmp/servers/srv-db1/setup-srv-db1.sh install`
     - Sur **`srv-db2`** : `sudo bash /tmp/servers/srv-db2/setup-srv-db2.sh install`
     - Sur **`srv-web`** : `sudo bash /tmp/servers/srv-web/setup-srv-web.sh install`
     - Sur **`client-sousse`** : `sudo bash /tmp/servers/client-sousse/setup-client-sousse.sh install`

2. **Étape B — Passage définitif en Host-Only & Câblage GNS3 (Obligatoire pour les Validations)** :
   - Dans les paramètres VMware de chaque VM, basculez sa carte réseau sur son **`VMnet` Host-Only dédié** (`VMnet2` à `VMnet5`). **Aucune autre carte réseau ne doit exister sur les VM.**
   - Dans GNS3 (`Edit → Preferences → VMware VMs → New`), importez `client-sousse`, `srv-web`, `srv-db1`, `srv-db2` (en décochant *"Allow GNS3 to override non custom VMware adapter"* pour conserver vos `VMnet2..5` Host-Only) — **ou** déposez un nœud `Cloud` relié à chaque interface `VMnet2..5` sur les ports exacts ci-dessus.
   - Appliquez la configuration IP finale dans chaque VM :
     - Sur **`srv-db1`** : `sudo bash /tmp/servers/srv-db1/setup-srv-db1.sh network`
     - Sur **`srv-db2`** :
       ```bash
       sudo bash /tmp/servers/srv-db2/setup-srv-db2.sh network
       sudo bash /tmp/servers/srv-db2/setup-srv-db2.sh replicate
       ```
     - Sur **`srv-web`** : `sudo bash /tmp/servers/srv-web/setup-srv-web.sh network`
     - Sur **`client-sousse`** :
       - Pour **Validation 2 (Semaine 6)** : `sudo bash /tmp/servers/client-sousse/setup-client-sousse.sh phase2`
       - Pour **Validation 3 (Janvier 2027)** : `sudo bash /tmp/servers/client-sousse/setup-client-sousse.sh phase3`

---

## 4. Récapitulatif des identifiants configurés

| Cible | Compte | Mot de passe | Origine autorisée / Usage |
|---|---|---|---|
| **Cisco (`RT-SOUSSE`, `SW-*`)** | `admin` | `ByzaciaAdmin#2026` | SSHv2 uniquement depuis `VLAN 99` (`172.16.0.224/28`) |
| **Apache `/direction/` (`.htaccess`)** | `directeur` | `ByzaciaDir2026` | Démo authentification HTTP Basic sur `portail.sousse.byzacia.tn/direction/` |
| **MySQL App (`srv-db1`)** | `app_byzacia` | `ByzaciaApp_2026!` | `172.16.0.194` uniquement (`SELECT, INSERT, UPDATE, DELETE` sur `byzacia.*`) |
| **MySQL Lecture Réplique (`srv-db2`)** | `app_ro` | `ByzaciaRO_2026!` | `172.16.0.194` uniquement (`SELECT` sur `byzacia.*`) |
| **MySQL Multi-Origine (`srv-db1`)** | `gestion` | `ByzaciaGest_2026!` | `VLAN 99` = `ALL` · `203.0.113.36` (DBA Sfax) = `DML+DDL` · `srv-web` = `SELECT` · ailleurs = **Refusé** |
| **MySQL Réplication** | `repl` | `ByzaciaRepl_2026!` | `172.16.0.196` (`srv-db2`) uniquement |
| **MySQL Exporter** | `exporter` | `ByzaciaMon_2026!` | `127.0.0.1` uniquement (`:9104`) |
