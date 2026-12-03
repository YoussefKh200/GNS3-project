# Cahier des Charges — Infrastructure du Site de Sousse (Byzacia Agro)

> **Note de lecture :** ce document est une déclinaison projet du cahier des charges officiel, complétée par les documents de suivi du groupe. En cas d'écart, l'énoncé officiel et les consignes confirmées par l'enseignant prévalent. Les choix décrits ici ne prouvent pas à eux seuls qu'une fonction a été testée. La messagerie est optionnelle dans l'énoncé; aucun barème de bonus n'y est défini, il faut le confirmer avec l'enseignant.

| Métadonnée | Détail |
|---|---|
| **Projet** | Projet Intégré Systèmes & Réseaux (3ᵉ année) — *Byzacia Agro* |
| **Périmètre du document** | **Site de Sousse** (Étudiant 3 · Filiale régionale — IPv4 uniquement) |
| **Responsable du site** | Haythem (Groupe 4 · 2026–2027) |
| **Services hébergés à Sousse** | **Hébergement d'applications Web (`Apache2 + mod_php`) et SGBD (`MySQL 8` Source + Réplique)** |
| **Outils imposés** | **GNS3 exclusivement** + Machines virtuelles sous **VMware** (cartes réseau **Host-Only uniquement**) |
| **Sources officielles** | `Cahier_des_Charges.docx` (énoncé officiel), `PI-SR_V1_Groupe1 (1).pptx.pdf` (Phase 1 validée), `livrable.txt` (grille Validation 2) |
| **Version** | 3.0 (Alignement complet Énoncé Officiel + Conception V1 + Jalons Validation 2 & Validation 3) |

---

## 1. Contexte Général et Découpage des Phases de Validation

### 1.1 Contexte de l'entreprise *Byzacia Agro*
**Byzacia Agro** est un groupe agroalimentaire spécialisé dans la transformation, le conditionnement et l'exportation d'huile d'olive. Son système d'information relie **quatre sites** (sans aucune liaison privée directe entre eux) à travers le cœur IPv4 public du fournisseur d'accès **Atlas Telecom** (`R = N + 1 = 5` routeurs en maillage complet OSPF zone 0) :

| Étudiant | Entité / Ville | Responsable | Version IP imposée | Espace interne | Sous-bloc public (`/28`) | Liaison FAI (`/30`) | Pôle de services hébergés |
|---|---|---|---|---|---|---|---|
| **Étudiant 1** | **Atlas Telecom** (FAI) | Anas | IPv4 uniquement | Cœur `R1`–`R5` | `203.0.113.0/24` (opérateur) | `.88`–`.127` (10 × `/30`) | Transit OSPF, accès Internet, routage vers `/28` |
| **Étudiant 2** | **Tunis** (Siège) | Ala | IPv6 uniquement | `2001:DB8:A::/48` | `203.0.113.0/28` | `.128/30` (`R1 .129` ↔ `.130`) | DNS primaire (`BIND9` + DNS64), Annuaire maître (`OpenLDAP`) |
| **Étudiant 3** | **Sousse** (Filiale) | **Haythem** | **IPv4 uniquement** | **`172.16.0.0/22`** | **`203.0.113.16/28`** | **`.132/30` (`R2 .133` ↔ `.134`)** | **Applications Web (`Apache2 + mod_php`) + SGBD (`MySQL 8` source & réplique)** |
| **Étudiant 4** | **Sfax** (Production) | Youssef / Miled | IPv4 uniquement | `172.16.4.0/22` | `203.0.113.32/28` | `.136/30` (`R3 .137` ↔ `.138`) | Supervision (`Prometheus`, `Alertmanager`, `Grafana`), DNS secondaire |
| **Étudiant 5** | **Bizerte** (Logistique) | Adem | IPv6 uniquement | `2001:DB8:B::/48` | `203.0.113.48/28` | `.140/30` (`R4 .141` ↔ `.142`) | Partage `NFSv4`, `vsftpd` (passif), Annuaire réplique (`OpenLDAP`) |

### 1.2 Jalons d'évaluation et périmètre par phase
L'architecture du site de Sousse est conçue dès le départ pour satisfaire successivement les deux démonstrations pratiques sans aucune refonte intermédiaire :

> [!IMPORTANT]
> **Règles impératives communes aux validations (`Cahier_des_Charges.docx` §4.2–4.3 & `livrable.txt`) :**
> 1. **VMware + Host-Only exclusivement** : Toutes les VM Linux (serveurs et clients) tournent sous **VMware** et leurs cartes réseau doivent impérativement être en mode **Host-Only** (`VMnet` dédié par VM, aucune carte NAT ou Bridged sur les VM). En Phase 3, l'accès Internet des VM transite uniquement à travers GNS3 et le FAI.
> 2. **Filtrage 100 % sur le routeur GNS3** : Aucun équipement additionnel, aucune VM pare-feu et aucun logiciel de filtrage hôte (`ufw`, `iptables`, `nftables`) ne doit être utilisé pour le filtrage réseau — tout se fait par listes de contrôle d'accès (ACL) séquentielles sur `RT-SOUSSE`.
> 3. **Maîtrise globale du projet** : Lors des soutenances (15–20 min en groupe suivies de questions individuelles), chaque étudiant peut être interrogé sur **n'importe quelle tâche du groupe** (FAI ou autres sites).

| Jalon | Échéance & Poids | Périmètre exigé pour le site de Sousse | Hors périmètre du jalon |
|---|---|---|---|
| **Phase 1** *(Validée)* | Semaine 2 | Conception globale (`PI-SR_V1`), études comparatives, plan VLSM, architectures physique et logique. | Déploiement pratique. |
| **Phase 2 (Validation 2)** | **Semaine 6 (50 % de la note finale)** · Démo live GNS3 · Aucun dépôt | **Fonctionnement autonome intra-site complet :**<br/>• Topologie GNS3 Sousse + VM VMware en **Host-Only** démarrées avant le créneau ;<br/>• ≥ 3 VLAN (`10, 20, 30, 99` + natif `999`) et routage inter-VLAN sur `RT-SOUSSE` ;<br/>• ≥ 3 commutateurs (`SW-CORE`, `SW-ACC1`, `SW-ACC2`) avec liens inter-switches agrégés (**EtherChannel statique `mode on` dans la configuration actuelle; ce n'est pas LACP**) ;<br/>• Configuration IP **automatique (DHCPv4)** sur `RT-SOUSSE` pour les postes clients ;<br/>• **ACL inter-VLAN** actives : démonstration d'un flux autorisé, d'un flux refusé et **lecture des compteurs de correspondance (`matches`)** ;<br/>• **Web + SGBD consommés depuis une VM cliente d'un autre VLAN** : accès **par nom**, ≥ 2 VirtualHosts par nom (racines et logs distincts), `.htaccess` (redirections, auth, pages d'erreur) sans redémarrage, `mod_php` intégré, **CRUD complet** sur MySQL, privilèges par couple `utilisateur@hôte`, `InnoDB` ACID + choix moteur par table, et réplication MySQL source → réplique RO. | Tunnels UDP vers le FAI, routage statique site ↔ FAI, NAT/PAT et publication publique, interopérabilité IPv4/IPv6, consommation ou dépendance inter-sites, filtrage inter-sites. |
| **Phase 3 (Validation Finale)** | **Session d'examens Janvier 2027** | **Intégration globale multi-sites à travers Atlas Telecom :**<br/>• Interconnexion `RT-SOUSSE Gi0/0` ↔ `R2` par tunnel UDP + route par défaut statique + connectivité Internet via GNS3/FAI ;<br/>• Script obligatoire **`DENY_PRIVATE_IP`** appliqué sur `Gi0/0` (`in` et `out`) ;<br/>• Publication **NAT statique** (`.18`, `.19`, `.20`) et sortie **PAT** (`.17`) + filtrage inter-sites ;<br/>• Utilisation obligatoire des **serveurs DNS du groupe** (Tunis `.5` / Sfax `.35`, avec forwarding Internet ex. `8.8.8.8`) ;<br/>• Consultation des applications Web de Sousse par leur nom depuis les sites IPv4 et IPv6 (NAT64 + DNS64) ;<br/>• Accès distant au SGBD (`.19:3306`) par le DBA d'un autre site (`.36`) et refus des accès directs non prévus ;<br/>• Collecte *pull* HTTP des métriques des serveurs et services de Sousse par Prometheus Sfax (`.34`) ;<br/>• Consommation depuis Sousse de l'annuaire LDAP Tunis (`.6`, session Linux sans compte local) et des partages NFSv4 / FTP passif de Bizerte (`.51`). | — |

---

## 2. Architecture Physique, Topologie GNS3 et Intégration VMware

### 2.1 Schéma de la topologie Sousse sous GNS3

```mermaid
flowchart TD
    FAI["FAI Atlas Telecom — R2<br/>203.0.113.133/30 (Tunnel UDP — Phase 3)"]
    RT["RT-SOUSSE (Cisco c7200)<br/>Gi0/0 : 203.0.113.134/30 (WAN)<br/>Gi1/0 : Trunk 802.1Q (.10, .20, .30, .99, natif 999)"]
    CORE["SW-CORE (c3725 + NM-16ESW)<br/>Racine STP Primaire (Priorité 4096)"]
    ACC1["SW-ACC1 (c3725 + NM-16ESW)<br/>Accès Postes Utilisateurs (VLAN 10 & 20)"]
    ACC2["SW-ACC2 (c3725 + NM-16ESW)<br/>Accès Serveurs & Admin-IT (VLAN 30 & 99)"]

    CL10["VM client-sousse (Debian 12 XFCE)<br/>VMware Host-Only VMnet2 — VLAN 10 (DHCP)"]
    VP20["Poste Direction (VPCS / VM)<br/>VLAN 20 (DHCP)"]
    WEB["VM srv-web (Debian 12 CLI)<br/>VMware Host-Only VMnet3 — VLAN 30 (172.16.0.194)"]
    DB1["VM srv-db1 (Debian 12 CLI)<br/>VMware Host-Only VMnet4 — VLAN 30 (172.16.0.195)"]
    DB2["VM srv-db2 (Debian 12 CLI)<br/>VMware Host-Only VMnet5 — VLAN 30 (172.16.0.196)"]
    ADM["VM / Poste Admin-IT<br/>VMware Host-Only VMnet6 / VPCS — VLAN 99 (DHCP)"]

    FAI -.->|"Phase 3 : Gi0/0 (UDP)"| RT
    RT ---|"Gi1/0 ↔ Fa1/0 (Trunk 802.1Q)"| CORE
    CORE ===|"Po1 : EtherChannel (2 liens)"| ACC1
    CORE ===|"Po2 : EtherChannel (2 liens)"| ACC2
    ACC1 ===|"Po3 : EtherChannel (2 liens)"| ACC2

    ACC1 --- CL10
    ACC1 --- VP20
    ACC2 --- WEB
    ACC2 --- DB1
    ACC2 --- DB2
    ACC2 --- ADM
```

### 2.2 Inventaire des équipements et machines virtuelles VMware

> [!WARNING]
> **Règle d'isolation VMware Host-Only dans GNS3 :**
> Chaque machine virtuelle VMware doit être attachée à **son propre réseau Host-Only dédié (`VMnetX`)** dans le *Virtual Network Editor* de VMware, avec :
> - **Mode** : *Host-only (connect VMs internally in a private network)* uniquement ;
> - **Service DHCP local VMware DÉSACTIVÉ** (*Use local DHCP service to distribute IP address to VMs* décoché sur chaque `VMnet`), afin que seul `RT-SOUSSE` attribue les adresses IP et que chaque trafic passe physiquement par le port du switch GNS3 correspondant.

| Équipement / VM | Plateforme | Carte réseau | Rôle | Ressources allouées |
|---|---|---|---|---|
| `RT-SOUSSE` | GNS3 Dynamips (`c7200`) | `Gi0/0` (WAN), `Gi1/0` (LAN) | Routage inter-VLAN, DHCPv4, ACL inter-VLAN/WAN, NAT/PAT (Phase 3) | 512 Mo RAM (`c7200-adventerprisek9-mz.153-3.XB12`) |
| `SW-CORE` | GNS3 (`c3725` + `NM-16ESW`) | `Fa1/0`..`Fa1/15` | Commutateur cœur, Racine STP primaire (`4096`), EtherChannel `Po1` & `Po2` | 256 Mo RAM + `disk0: 16 Mo` (`vlan.dat`) |
| `SW-ACC1` | GNS3 (`c3725` + `NM-16ESW`) | `Fa1/0`..`Fa1/15` | Commutateur d'accès métiers (`VLAN 10`, `VLAN 20`), EtherChannel `Po1` & `Po3` | 256 Mo RAM + `disk0: 16 Mo` (`vlan.dat`) |
| `SW-ACC2` | GNS3 (`c3725` + `NM-16ESW`) | `Fa1/0`..`Fa1/15` | Commutateur d'accès `VLAN 30` & `VLAN 99`, Racine STP sec. (`8192`), `Po2` & `Po3` | 256 Mo RAM + `disk0: 16 Mo` (`vlan.dat`) |
| `srv-web` | **VMware** (Debian 12 sans GUI) | **Host-Only `VMnet3`** (`VLAN 30`) | Serveur `Apache2 + mod_php` (≥ 2 VirtualHosts, `.htaccess`, app CRUD PHP) + exporters | 1 vCPU / 1 Go RAM / 10 Go disque |
| `srv-db1` | **VMware** (Debian 12 sans GUI) | **Host-Only `VMnet4`** (`VLAN 30`) | Serveur `MySQL 8` **Source** (`InnoDB` ACID, moteurs par table, `user@host`) + exporters | 1 vCPU / 1,5 Go RAM / 15 Go disque |
| `srv-db2` | **VMware** (Debian 12 sans GUI) | **Host-Only `VMnet5`** (`VLAN 30`) | Serveur `MySQL 8` **Réplique** (`read_only = ON`) + exporters | 1 vCPU / 1 Go RAM / 15 Go disque |
| `client-sousse` | **VMware** (Debian 12 + **XFCE**) | **Host-Only `VMnet2`** (`VLAN 10`, ou basculable `VLAN 99`) | Poste client graphique (navigateur Web, client `mysql`, `ssh`, `ldap-utils`, `nfs-common`, FTP) | 2 vCPU / 2 Go RAM / 20 Go disque |
| `VPCS-COMMERCIAL` / `DIRECTION` / `ADMIN-IT` | GNS3 (`VPCS`) | Ports d'accès dédiés | Postes légers permanents dans `VLAN 10`, `VLAN 20` et `VLAN 99` pour tests simultanés DHCP/ACL | Léger (< 10 Mo) |

### 2.3 Matrice de câblage GNS3 (sans conflit de ports)

| Équipement A | Interface(s) A | Équipement B | Interface(s) B | Configuration du lien |
|---|---|---|---|---|
| `RT-SOUSSE` | `Gi0/0` | Cloud Tunnel UDP (`R2` FAI) | Tunnel UDP (Phase 3) | Lien WAN `/30` (`203.0.113.134/30` ↔ `.133/30`) |
| `RT-SOUSSE` | `Gi1/0` | `SW-CORE` | `FastEthernet1/0` | Trunk 802.1Q (`native vlan 999`, `allowed vlan 10,20,30,99`) |
| `SW-CORE` | `FastEthernet1/1`, `FastEthernet1/2` | `SW-ACC1` | `FastEthernet1/1`, `FastEthernet1/2` | **`Port-channel1`** — EtherChannel `mode on`, Trunk (`native 999`, `allowed 10,20,30,99`) |
| `SW-CORE` | `FastEthernet1/3`, `FastEthernet1/4` | `SW-ACC2` | `FastEthernet1/1`, `FastEthernet1/2` | **`Port-channel2`** — EtherChannel `mode on`, Trunk (`native 999`, `allowed 10,20,30,99`) |
| `SW-ACC1` | `FastEthernet1/3`, `FastEthernet1/4` | `SW-ACC2` | `FastEthernet1/3`, `FastEthernet1/4` | **`Port-channel3`** — EtherChannel `mode on`, Trunk (`native 999`, `allowed 10,20,30,99`) |
| `SW-ACC1` | `FastEthernet1/5`, `FastEthernet1/6` | `user-sousse` (Host-Only), `VPCS-COMMERCIAL` | `ens33` / `eth0` | Accès **`VLAN 10`** (`COMMERCIAL` — Frontend uniquement) + `PortFast` |
| `SW-ACC1` | `FastEthernet1/7` | `VPCS-DIRECTION` | `eth0` | Accès **`VLAN 20`** (`DIRECTION`) + `PortFast` |
| `SW-ACC1` | `FastEthernet1/8` | `admin-sousse` (Host-Only) | `ens33` | Accès **`VLAN 99`** (`ADMIN-IT` — Accès complet ERP/SGBD/SSH) + `PortFast` |
| `SW-ACC2` | `FastEthernet1/5` | `srv-web` (Host-Only) | `ens33` | Accès **`VLAN 30`** (`SERVEURS` — `172.16.0.194` Apache2 + PHP) + `PortFast` |
| `SW-ACC2` | `FastEthernet1/6` | `srv-sgbd` (Host-Only) | `ens33` | Accès **`VLAN 30`** (`SERVEURS` — `172.16.0.195` MySQL 8.4) + `PortFast` |
| `SW-ACC2` | `FastEthernet1/8` | `VPCS-ADMIN-IT` | `eth0` | Accès **`VLAN 99`** (`ADMIN-IT`) + `PortFast` |
| *Tous switches* | *Tous les autres ports libres* | — | — | `switchport access vlan 999`, `shutdown` |

---

## 3. Plan d'Adressage VLSM et Public

### 3.1 Découpage VLSM du bloc privé de Sousse (`172.16.0.0/22`)
À partir de la classe B privée `172.16.0.0/12`, Sousse reçoit `172.16.0.0/22` (1 024 adresses), découpé par **VLSM** selon les effectifs estimés sans chevauchement :

| VLAN | Nom | Effectif estimé | Sous-réseau & Masque | Hôtes utiles | Passerelle (`RT-SOUSSE`) | Plage utile | Attribution IP |
|---|---|---|---|---|---|---|---|
| **10** | `COMMERCIAL` | 100 postes | `172.16.0.0/25` (`255.255.255.128`) | 126 | `172.16.0.1` (`Gi1/0.10`) | `.1` – `.126` (bcast `.127`) | **DHCPv4** sur `RT-SOUSSE` (`.1–.10` exclus) |
| **20** | `DIRECTION` | 50 postes | `172.16.0.128/26` (`255.255.255.192`) | 62 | `172.16.0.129` (`Gi1/0.20`) | `.129` – `.190` (bcast `.191`) | **DHCPv4** sur `RT-SOUSSE` (`.129–.138` exclus) |
| **30** | `SERVEURS` | 20 serveurs | `172.16.0.192/27` (`255.255.255.224`) | 30 | `172.16.0.193` (`Gi1/0.30`) | `.193` – `.222` (bcast `.223`) | **Statique uniquement** |
| **99** | `ADMIN-IT` | 10 postes | `172.16.0.224/28` (`255.255.255.240`) | 14 | `172.16.0.225` (`Gi1/0.99`) | `.225` – `.238` (bcast `.239`) | **DHCPv4** sur `RT-SOUSSE` (`.225–.229` exclus ; `.226` réservable admin fixe) |
| **999** | `UNUSED-NATIVE` | 0 | *Aucun adressage IP* | — | `Gi1/0.999` (`native`, sans IP) | — | VLAN natif 802.1Q & parking des ports éteints |
| *Rés.* | *Réserve Sousse* | Extension | `172.16.0.240/28` + `172.16.1.0`–`172.16.3.255` | 782 | — | `172.16.0.240` – `172.16.3.255` | Croissance future de la filiale |

### 3.2 Adressage statique des serveurs (`VLAN 30`)

| Machine | Nom DNS interne / public | IP privée (`/27`) | Passerelle | Services hébergés & ports |
|---|---|---|---|---|
| `srv-web` | `web.sousse.byzacia.tn`<br/>Alias VHosts : `portail.sousse.byzacia.tn` (`www.byzacia.tn`), `erp.sousse.byzacia.tn` | `172.16.0.194` | `172.16.0.193` | Apache2 + `mod_php` (`TCP 80, 443`), SSH (`TCP 22`), Node Exporter (`TCP 9100`), Apache Exporter (`TCP 9117`) |
| `srv-db1` | `db1.sousse.byzacia.tn` (`db.byzacia.tn`) | `172.16.0.195` | `172.16.0.193` | MySQL 8 **Source** (`TCP 3306`), SSH (`TCP 22`), Node Exporter (`TCP 9100`), MySQLd Exporter (`TCP 9104`) |
| `srv-db2` | `db2.sousse.byzacia.tn` | `172.16.0.196` | `172.16.0.193` | MySQL 8 **Réplique RO** (`TCP 3306`), SSH (`TCP 22`), Node Exporter (`TCP 9100`), MySQLd Exporter (`TCP 9104`) |

### 3.3 Adressage WAN et Sous-bloc public (`203.0.113.16/28` — Phase 3)
- **Lien WAN point-à-point Sousse ↔ FAI `R2`** : `203.0.113.132/30` (`R2 = 203.0.113.133`, `RT-SOUSSE Gi0/0 = 203.0.113.134`).
- **Affectation justifiée du `/28` public de Sousse (`203.0.113.16/28`, 14 adresses utiles `.17`–`.30`)** :

| Adresse publique | Mécanisme | Cible interne | Usage en Phase 3 (Intégration globale) |
|---|---|---|---|
| `203.0.113.17` | **PAT (overload)** | `172.16.0.0/22` | Sortie des postes/serveurs de Sousse vers le FAI, les autres sites et Internet |
| `203.0.113.18` | **NAT statique** | `srv-web` (`172.16.0.194`) | Publication HTTP/HTTPS (`80/443`) vers tous les sites (IPv4 et IPv6 via NAT64/DNS64) + Supervision Sfax (`9100`, `9117`) |
| `203.0.113.19` | **NAT statique** | `srv-db1` (`172.16.0.195`) | Publication MySQL (`3306`) pour l'administration distante DBA Sfax (`203.0.113.36`) + Supervision Sfax (`9100`, `9104`) |
| `203.0.113.20` | **NAT statique** | `srv-db2` (`172.16.0.196`) | Collecte des métriques (`9100`, `9104`) de la réplique par Prometheus Sfax (`203.0.113.34`) |
| `203.0.113.21` | **NAT statique** | `srv-mail` (`172.16.0.197`) | SMTP (`25`), submission (`587`), IMAPS (`993`) et POP3S (`995`) — service optionnel |
| `203.0.113.22` – `.30` | Réserve | — | 9 adresses publiques réservées aux évolutions futures |

---

## 4. Exigences du Volet Réseau et Filtrage (ACL)

### 4.1 Commutation et Haute Disponibilité (`SW-CORE`, `SW-ACC1`, `SW-ACC2`) — *Phases 2 & 3*
1. **Segmentation VLAN** : Déclarer les VLAN `10`, `20`, `30`, `99` et `999` en mode `vtp transparent` sur les 3 commutateurs (`c3725 + NM-16ESW`, stockés de façon persistante sur `disk0:vlan.dat`).
2. **Agrégation de liens (EtherChannel)** : Regrouper les doubles liaisons inter-commutateurs en 3 Port-channels (`channel-group 1/2/3 mode on`) configurés en trunk 802.1Q (`native vlan 999`, `allowed vlan 10,20,30,99`). Le mode `on` crée une agrégation statique; ne pas la désigner comme LACP.
3. **Spanning Tree (`PVST`)** : Configurer `SW-CORE` en pont racine primaire (`priority 4096`) et `SW-ACC2` en secondaire (`priority 8192`) sur les VLAN `10, 20, 30, 99`. Activer `PortFast` sur les ports d'accès, et éteindre (`shutdown` dans `VLAN 999`) tous les ports inutilisés.

### 4.2 Routage inter-VLAN, DHCPv4 et NAT (`RT-SOUSSE`)
1. **Router-on-a-Stick (`Phases 2 & 3`)** : Sous-interfaces 802.1Q `Gi1/0.10`, `Gi1/0.20`, `Gi1/0.30`, `Gi1/0.99` et `Gi1/0.999` (`native`).
2. **DHCPv4 sur le routeur (`Phases 2 & 3`)** : Pools `VLAN10-COMMERCIAL`, `VLAN20-DIRECTION` et `VLAN99-ADMIN` avec exclusions des passerelles, `default-router`, `dns-server 203.0.113.5 203.0.113.35` et `domain-name sousse.byzacia.tn`.
   - *Note de transition Phase 2 → Phase 3 pour la résolution de noms* : En **Phase 2** (tunnels FAI hors périmètre), la VM cliente `client-sousse` dispose des entrées de test dans `/etc/hosts` pointant `portail.sousse.byzacia.tn` (`www.byzacia.tn`) et `erp.sousse.byzacia.tn` vers `172.16.0.194` afin de démontrer l'accès par nom et les VirtualHosts d'un VLAN à l'autre. En **Phase 3**, ces entrées locales sont supprimées et la résolution passe **obligatoirement** par les serveurs DNS `BIND9` du groupe (`203.0.113.5` / `203.0.113.35`), qui renvoient `172.16.0.194` à la vue interne Sousse et `203.0.113.18` aux autres sites (ainsi que la synthèse `AAAA` DNS64 aux sites IPv6).
3. **Routage WAN & Traduction d'adresses (`Phase 3`)** :
   - Route statique par défaut `ip route 0.0.0.0 0.0.0.0 203.0.113.133`.
   - Correspondances NAT statiques `.18` ↔ `.194`, `.19` ↔ `.195`, `.20` ↔ `.196` (si la réplique est publiée) et `.21` ↔ `.197` pour le mail bonus; PAT dynamique `overload` sur `203.0.113.17` pour `172.16.0.0/22`.

### 4.3 Filtrage par ACL sur `RT-SOUSSE` (sans équipement/logiciel tiers)

#### A. Script obligatoire sur l'interface WAN (`Gi0/0` — *Phase 3*, conforme à `Cahier_des_Charges.docx` §4.1)
Le script officiel ci-dessous est appliqué **tel quel** en entrée et en sortie de l'interface WAN `Gi0/0` :
```ios
! Script obligatoire - Filtrage des adresses privées (RFC 1918)
! A appliquer sur l'interface WAN de CHAQUE routeur (clients + FAI)
ip access-list extended DENY_PRIVATE_IP
 deny   ip 10.0.0.0 0.255.255.255 any
 deny   ip 172.16.0.0 0.15.255.255 any
 deny   ip 192.168.0.0 0.0.255.255 any
 permit ip any any
interface GigabitEthernet0/0
 ip access-group DENY_PRIVATE_IP in
 ip access-group DENY_PRIVATE_IP out
```

#### B. Politiques de filtrage métier inter-VLAN (*Phase 2 & 3*) et inter-sites (*Phase 3*)
Conformément à la section 2.4.3 de `Cahier_des_Charges.docx`, chaque politique est exprimée sous forme de **liste ordonnée séquentielle** terminée par le refus implicite (ou un `deny ip any any` explicite permettant d'observer directement le compteur de paquets rejetés lors de `show ip access-lists` !) :

| Nom de l'ACL | Interface & Sens | Règles séquentielles mises en œuvre | Cas démontrés (compteurs `matches`) |
|---|---|---|---|
| **`ACL-VLAN-USERS`** | `Gi1/0.10 in`<br/>`Gi1/0.20 in` | 1. **Refus explicite** de SSH (`TCP 22`) vers toute destination (`deny tcp any any eq 22`)<br/>2. **Refus explicite** de MySQL (`TCP 3306`) vers `VLAN 30` et `.19` (`deny tcp any 172.16.0.192 0.0.0.31 eq 3306`)<br/>3. Autorisation des retours `established` depuis `VLAN 99`, puis **refus explicite** vers `VLAN 99` (`172.16.0.224/28`)<br/>4. **Autorisation stricte des seuls ports des services consommés** : DHCP (`UDP 67/68`), DNS (`UDP/TCP 53`), Web (`TCP 80, 443`), LDAP (`TCP 389`), NFSv4 (`TCP 2049`), FTP (`TCP 21`, `40000–40100`), Messagerie bonus vers `srv-mail` (`TCP 587, 993, 995`), et ICMP (`echo`, `echo-reply`)<br/>5. **Refus final** (`deny ip any any`) | • **Autorisé** : Navigation HTTP/HTTPS depuis `VLAN 10` vers `srv-web` (`172.16.0.194:80/443`) → compteur `permit` s'incrémente.<br/>• **Refusé** : Connexion directe `mysql` (`:3306`) ou `ssh` (`:22`) depuis `VLAN 10` vers `srv-db1`/`srv-web` → bloquée et compteur `deny` s'incrémente. |
| **`ACL-PROTECT-SERVEURS`** | `Gi1/0.30 out` | *(Protège le VLAN 30 à la fois contre les VLAN locaux et contre les accès WAN après NAT entrant !)*<br/>1. Autorisation des réponses aux connexions initiées par les serveurs (`tcp established`, réponses DNS `UDP 53`, ICMP `echo-reply`/`unreachable`/`time-exceeded`)<br/>2. **SSH (`TCP 22`)** : autorisé **uniquement** depuis `VLAN 99` (`172.16.0.224/28`) ; refus explicite depuis toute autre source (`deny tcp any any eq 22`)<br/>3. **Web (`TCP 80, 443`)** : autorisé depuis `any` vers `srv-web` (`172.16.0.194`)<br/>4. **SGBD (`TCP 3306`)** : autorisé **uniquement** depuis `VLAN 99` (`172.16.0.224/28`) vers `.195`/`.196` et depuis le DBA Sfax (`host 203.0.113.36`) vers `srv-db1` (`.195`) ; refus explicite de toute autre source (`deny tcp any any eq 3306`)<br/>5. **Supervision (`TCP 9100, 9104, 9117`)** : autorisé uniquement depuis Prometheus Sfax (`host 203.0.113.34`) et `VLAN 99` (`172.16.0.224/28`)<br/>6. Diagnostic ICMP `echo` autorisé vers `.194`/`.195`/`.196`<br/>7. **Refus final** (`deny ip any any`) | • **Phase 2** : Seul `VLAN 99` atteint SSH (`:22`) et MySQL (`:3306`) depuis un autre VLAN.<br/>• **Phase 3** : Un client externe quelconque (IPv4 ou IPv6 NAT64) atteint le Web (`.18:80/443`) mais est **refusé** sur `.19:3306` ; seul le DBA Sfax (`.36`) atteint `.19:3306` et seul Prometheus Sfax (`.34`) interroge les exporters. |
| **`ACL-VTY-ADMIN`** | `line vty 0 4` (`access-class in`) | `permit 172.16.0.224 0.0.0.15` puis `deny any` | Seul `VLAN 99` peut administrer `RT-SOUSSE` en SSHv2. |

Pour le serveur mail bonus, `ACL-PROTECT-SERVEURS` autorise uniquement les ports TCP `25`, `587`, `993` et `995` vers `172.16.0.197`. Postfix doit refuser le relais non authentifié; l'ACL n'est pas un contrôle d'authentification.

---

## 5. Exigences du Volet Système (Serveurs Debian 12 — Pile LAMP)

Conformément au **Besoin 3** de `Cahier_des_Charges.docx` (§2.4.2) et à la grille de `livrable.txt`, l'ensemble forme la **pile logicielle libre classique LAMP** (**L**inux Debian 12 + **A**pache2 + **M**ySQL 8 + **P**HP intégré).

### 5.1 Serveur Web — `srv-web` (`172.16.0.194`)
1. **WB-01 — Architecture modulaire dynamique** :
   - Serveur HTTP **Apache2** dont les fonctionnalités sont chargées dynamiquement par modules activables individuellement sans recompilation (`a2enmod rewrite ssl headers auth_basic authn_file status php8.2`).
2. **WB-02 — Exécution PHP intégrée au serveur HTTP (sans service externe)** :
   - Utilisation impérative du module **`libapache2-mod-php`** (`php-mysql`) exécutant PHP directement dans le processus Apache (**interdiction d'utiliser `php-fpm`** ou un serveur applicatif externe).
3. **WB-03 — Hébergement virtuel par nom (≥ 2 applications distinctes sur la même IP)** :
   Chaque hôte virtuel possède **son propre nom DNS**, **son propre `DocumentRoot`** et **ses propres journaux d'accès et d'erreurs** :
   - **VirtualHost 1 — `portail.sousse.byzacia.tn` (alias `www.byzacia.tn`)** :
     - Racine : `/var/www/portail-byzacia/`
     - Journaux dédiés : `/var/log/apache2/portail_access.log` et `/var/log/apache2/portail_error.log`
     - Rôle : Portail institutionnel du groupe Byzacia Agro (présentation des 4 sites, catalogue huile d'olive, état de santé de la plateforme), disponible en HTTP (`:80`) et HTTPS (`:443`).
   - **VirtualHost 2 — `erp.sousse.byzacia.tn` (alias `app.byzacia.tn`)** :
     - Racine : `/var/www/erp-byzacia/`
     - Journaux dédiés : `/var/log/apache2/erp_access.log` et `/var/log/apache2/erp_error.log`
     - Rôle : Application métier dynamique de gestion des lots d'huile d'olive et des commandes commerciales, connectée à `srv-db1` (écriture/lecture) et `srv-db2` (lecture réplique), permettant d'exécuter depuis le navigateur d'un autre VLAN les **4 opérations CRUD** :
       - **C**reate (`INSERT` d'un nouveau lot / commande) ;
       - **R**ead (`SELECT` et recherche filtrée des lots / commandes) ;
       - **U**pdate (`UPDATE` du statut, du stock ou du prix d'un lot) ;
       - **D**elete (`DELETE` d'un enregistrement).
4. **WB-04 — Surcharge locale par fichiers `.htaccess` (sans modification globale ni redémarrage)** :
   Avec `AllowOverride All` activé sur l'arborescence des applications, mise en œuvre et démonstration à chaud des **trois mécanismes exigés par l'énoncé** :
   - **Redirections / réécriture d'URL** (`RewriteEngine On` / `Redirect`) dans `/var/www/erp-byzacia/.htaccess` ;
   - **Restriction d'accès par authentification** (`AuthType Basic`, `.htpasswd`) sur un sous-répertoire sensible `/var/www/portail-byzacia/direction/` ;
   - **Pages d'erreur personnalisées** (`ErrorDocument 404 /erreurs/404.html`, `ErrorDocument 403 /erreurs/403.html`).

### 5.2 Serveur SGBD Source — `srv-db1` (`172.16.0.195`)
1. **DB-01 — SGBD relationnel SQL client/serveur accessible sur le réseau** :
   - Déploiement de **MySQL 8** en écoute réseau (`bind-address = 0.0.0.0`, port TCP `3306`) hébergeant la base de données métier `byzacia`.
2. **DB-02 — Moteur transactionnel ACID par défaut & choix du moteur table par table** :
   - Moteur par défaut **`InnoDB`** (`default_storage_engine = InnoDB`) respectant les propriétés **ACID** (clés étrangères `FOREIGN KEY`, transactions `START TRANSACTION` / `COMMIT` / `ROLLBACK`).
   - Démonstration explicite de moteurs de stockage interchangeables **table par table** dans la base `byzacia` :
     - Tables cœur métier (`lots_huile`, `commandes_clients`) en **`ENGINE=InnoDB`** (transactionnel ACID) ;
     - Table d'historique de consultation / archivage léger (`journal_visites`) en **`ENGINE=MyISAM`** et/ou table de session éphémère en **`ENGINE=MEMORY`**, vérifiable via `SHOW TABLE STATUS FROM byzacia;`.
3. **DB-03 — Comptes et privilèges par couple `« utilisateur – hôte d'origine »`** :
   L'énoncé exige explicitement deux preuves complémentaires :
   - **Restriction stricte du compte applicatif** :
     - `'app_byzacia'@'172.16.0.194'` → `SELECT, INSERT, UPDATE, DELETE` sur `byzacia.*` (**accepté exclusivement depuis l'IP du serveur Web `172.16.0.194`**, refusé par MySQL depuis tout autre hôte comme `srv-db2`, `client-sousse` ou Sfax).
   - **Différenciation des droits d'un MÊME nom d'utilisateur selon l'hôte/réseau d'origine** :
     - `'gestion'@'172.16.0.224/255.255.255.240'` (depuis le `VLAN 99 ADMIN-IT` local de Sousse) → **`ALL PRIVILEGES`** sur `byzacia.*` ;
     - `'gestion'@'203.0.113.36'` (depuis le DBA distant du site de Sfax à travers le FAI) → **`SELECT, INSERT, UPDATE, DELETE, CREATE, INDEX`** sur `byzacia.*` ;
     - `'gestion'@'172.16.0.194'` (depuis `srv-web`) → **`SELECT` uniquement** sur `byzacia.*` ;
     - Depuis toute autre adresse (ex. `VLAN 10`, `VLAN 20`, autre IP publique) → **aucun droit / connexion refusée**.
   - **Comptes techniques dédiés** :
     - `'repl'@'172.16.0.196'` → `REPLICATION SLAVE` sur `*.*` (réservé à `srv-db2`) ;
     - `'exporter'@'127.0.0.1'` → `PROCESS, REPLICATION CLIENT, SELECT` (réservé à l'agent local `mysqld_exporter`).
4. **DB-04 — Journalisation binaire pour réplication** :
   - `server-id = 195`, `log_bin = mysql-bin`, `binlog_format = ROW`, `gtid_mode = ON`, `enforce_gtid_consistency = ON`.

### 5.3 Serveur SGBD Réplique — `srv-db2` (`172.16.0.196`)
1. **DB-05 — Réplication temps réel & Consultation en lecture seule** :
   - Configuration `server-id = 196`, `relay_log = mysql-relay`, `gtid_mode = ON`, `enforce_gtid_consistency = ON`, **`read_only = ON`** et **`super_read_only = ON`**.
   - Synchronisation automatique (`SOURCE_AUTO_POSITION = 1`) depuis `srv-db1` (`172.16.0.195:3306`).
   - Compte `'app_ro'@'172.16.0.194'` (`SELECT` sur `byzacia.*`) utilisé par un tableau de bord de lecture dans l'ERP PHP pour afficher en direct les données lues depuis la réplique `srv-db2` et démontrer que toute écriture directe sur `srv-db2` est refusée.

### 5.4 Supervision et Consommation des Services Groupe (*Préparés dès le déploiement, validés en Phase 3*)
1. **MO-01 — Agents d'exportation HTTP (« pull » Prometheus) avec unités `systemd` actives** :
   - Sur `srv-web` : `prometheus-node-exporter` (`:9100`) et `prometheus-apache-exporter` (`:9117`, connecté au `server-status` local d'Apache).
   - Sur `srv-db1` et `srv-db2` : `prometheus-node-exporter` (`:9100`) et `prometheus-mysqld-exporter` (`:9104`).
2. **IT-01 — Intégration cliente aux services des autres sites (Phase 3)** :
   - **DNS (`Besoin 2`)** : Bascule de `client-sousse` et des serveurs sur les DNS `BIND9` du groupe (`203.0.113.5` primaire Tunis, `203.0.113.35` secondaire Sfax).
   - **Annuaire OpenLDAP (`Besoin 1`)** : Configuration de `libnss-ldapd` / `libpam-ldapd` (`nslcd`) + `pam_mkhomedir` sur `client-sousse` pointant vers `ldap://203.0.113.6` (`dc=byzacia,dc=tn`) afin de permettre **l'ouverture de session Linux par un utilisateur de l'annuaire sans compte local** à travers le FAI.
   - **NFSv4 & FTP passif (`Besoin 5`)** : Installation de `nfs-common` (`idmapd` aligné sur `byzacia.tn`) et d'un client FTP (`lftp` / `filezilla`) sur `client-sousse` pour monter les exports NFSv4 (`203.0.113.51`) et transférer des fichiers en **mode passif** à travers le PAT de `RT-SOUSSE` et la correspondance statique de Bizerte.

### 5.5 Messagerie optionnelle — Extension bonus proposée

Cette extension n'est pas requise pour le socle obligatoire et aucun nombre de points bonus n'est précisé dans l'énoncé officiel. Elle est préparée sur une VM dédiée `srv-mail` en `VLAN 30` (`172.16.0.197/27`), publiée en phase 3 sur l'adresse simulée `203.0.113.21`.

- **Transfert SMTP :** Postfix, distinct du serveur d'accès aux boîtes.
- **Accès aux boîtes :** Dovecot, avec IMAP et POP3 activés et TLS obligatoire; stockage Maildir.
- **Client :** Thunderbird sur deux postes GUI de VLAN différents.
- **Authentification :** Dovecot s'appuie sur l'annuaire LDAP central; le compte de lecture LDAP et les attributs `mail`/`posixAccount` doivent être confirmés avec l'équipe annuaire.
- **DNS :** le serveur DNS du groupe doit publier l'hôte mail et le MX du domaine. Les vues internes/externes et la résolution IPv6 par DNS64 doivent respecter le plan du groupe.
- **Sécurité réseau :** seuls SMTP (`25`), submission authentifiée (`587`), IMAPS (`993`) et POP3S (`995`) sont publiés vers `srv-mail`. Postfix refuse le relais non authentifié; le certificat initial est auto-signé pour le laboratoire.
- **Dépendance de phase 2 :** l'annuaire central est prévu sur un autre site; s'il n'est pas joignable durant la validation intra-site, la démonstration d'authentification LDAP doit être planifiée/clarifiée avec le tuteur. Aucun compte local de secours ne doit être présenté comme authentification LDAP.

---

## 6. Livrables du Projet Sousse

Bien qu'aucun dépôt Blackboard ne soit exigé en Semaine 6 (évaluation 100 % sur démonstration live), l'ensemble des configurations, scripts et guides est structuré proprement dans ce dépôt pour garantir un déploiement rapide, fiable et documenté pour tout le groupe :

| # | Livrable | Chemin dans le dépôt | Rôle |
|---|---|---|---|
| **L1** | Cahier des charges Sousse | `documentation/CAHIER-DES-CHARGES.md` | Référence complète des exigences Phase 2 et Phase 3. |
| **L2** | Projet GNS3 Sousse | `Byzacia Sousse infrastructure.gns3` | Topologie complète (`RT-SOUSSE` + 3 switches `c3725 + NM-16ESW` en triangle EtherChannel + intégration VMware Host-Only + Cloud WAN UDP). |
| **L3** | Configurations Cisco | `configs/network/` (`RT-SOUSSE.cfg`, `SW-CORE.cfg`, `SW-ACC1.cfg`, `SW-ACC2.cfg`) | Configurations complètes des équipements réseau (avec profil Phase 2 autonome et extension WAN/NAT Phase 3). |
| **L4** | Déploiement Serveurs & App | `configs/servers/` (`srv-web/`, `srv-db1/`, `srv-db2/`, `client-sousse/`) | Scripts d'installation Debian 12, VirtualHosts Apache, `.htaccess`, application PHP CRUD + vue réplique, schéma SQL `byzacia.sql` (`InnoDB` + `MyISAM`/`MEMORY` + comptes `user@host`), réplication GTID et exporters. |
| **L5** | Scénario de démo & Recette | `documentation/CAHIER-DE-TESTS.md` | Runbook minuté pour la démonstration live de **Validation 2 (Semaine 6)** et de **Validation 3 (Janvier 2027)** avec toutes les commandes exactes à taper devant le jury. |

---

## 7. Checklist Officielle de Validation

### 7.1 Checklist Validation 2 — Semaine 6 (50 % de la note finale — Intra-Site)
- [ ] **V2-01 (VMware Host-Only)** : Topologie GNS3 et VM démarrées avant le créneau ; **toutes** les cartes réseau des VM (`srv-web`, `srv-db1`, `srv-db2`, `client-sousse`) sont vérifiées en mode **Host-Only** (`VMnet` dédiés, DHCP VMware désactivé).
- [ ] **V2-02 (VLAN & Routage inter-VLAN)** : 4 VLAN actifs (`10`, `20`, `30`, `99`) + natif `999` créés sur les 3 switches (`show vlan-switch brief`) ; routage inter-VLAN opérationnel via `RT-SOUSSE Gi1/0.x`.
- [ ] **V2-03 (Agrégation EtherChannel sur 3 commutateurs)** : `show etherchannel summary` confirme `Po1`, `Po2` et `Po3` actifs `(SU)` avec 2 ports `(P)` chacun ; `SW-CORE` est racine STP (`Priority 4096`).
- [ ] **V2-04 (Adressage automatique DHCP)** : `client-sousse` (`VLAN 10`) et les postes `VLAN 20` / `VLAN 99` reçoivent automatiquement leur IP, masque VLSM, passerelle et domaine depuis le serveur DHCP de `RT-SOUSSE` (`show ip dhcp binding`).
- [ ] **V2-05 (Filtrage ACL inter-VLAN & Compteurs)** :
  - Depuis `client-sousse` (`VLAN 10`), l'accès HTTP/HTTPS à `srv-web` **aboutit** ;
  - Depuis `client-sousse` (`VLAN 10`), une tentative `ssh 172.16.0.194` ou `mysql -h 172.16.0.195` est **refusée** (alors qu'elle réussit depuis `VLAN 99`) ;
  - `show ip access-lists` sur `RT-SOUSSE` affiche clairement l'incrémentation des **compteurs de correspondance (`matches`)** sur les règles `permit` et `deny`.
- [ ] **V2-06 (VirtualHosts par nom & `mod_php` depuis un autre VLAN)** : Depuis le navigateur de `client-sousse` (`VLAN 10`), accès par nom à **`http://portail.sousse.byzacia.tn`** et **`http://erp.sousse.byzacia.tn`** servis par la même IP `172.16.0.194`, avec vérification des journaux d'accès séparés (`portail_access.log` vs `erp_access.log`) et du module `php` chargé dans Apache (sans `php-fpm`).
- [ ] **V2-07 (Surcharge `.htaccess` à chaud)** : Démonstration sans redémarrer Apache d'une redirection d'URL, de la protection par mot de passe sur `/direction/` et d'une page `404` personnalisée.
- [ ] **V2-08 (Application CRUD sur le SGBD)** : Depuis `client-sousse` (`VLAN 10`) sur `erp.sousse.byzacia.tn`, exécution complète d'un **Ajout (Create)**, d'un **Affichage (Read)**, d'une **Modification (Update)** et d'une **Suppression (Delete)** persistés dans `MySQL` sur `srv-db1`.
- [ ] **V2-09 (Droits MySQL `utilisateur@hôte`, ACID & Moteurs)** :
  - Preuve que `'app_byzacia'@'172.16.0.194'` fonctionne depuis `srv-web` mais est rejeté depuis un autre hôte ;
  - Preuve que le compte `'gestion'` dispose de droits différents selon l'adresse d'origine (`VLAN 99` vs `srv-web` vs refus ailleurs) ;
  - Preuve d'une transaction `InnoDB` (`ROLLBACK`) et de moteurs distincts par table (`SHOW TABLE STATUS`).
- [ ] **V2-10 (Réplication MySQL Source → Réplique RO)** : Toute opération CRUD faite sur `srv-db1` via l'ERP apparaît instantanément en lecture sur `srv-db2` (`SHOW REPLICA STATUS\G` OK), et une tentative d'écriture directe sur `srv-db2` est rejetée (`read_only`).

### 7.2 Checklist Validation 3 — Janvier 2027 (Intégration Globale Inter-Sites)
- [ ] **V3-01 (Tunnel UDP, Routage statique & Host-Only + Internet)** : Liaison `RT-SOUSSE Gi0/0` ↔ `R2` active via tunnel UDP ; accès Internet fonctionnel depuis les VM Sousse (toujours en **Host-Only**) à travers GNS3 et le FAI.
- [ ] **V3-02 (Script `DENY_PRIVATE_IP` & Filtrage inter-sites)** : Script obligatoire actif `in`/`out` sur `Gi0/0` ; accès direct à `.19:3306` bloqué depuis un poste utilisateur distant (IPv4 et IPv6) et autorisé uniquement depuis le DBA Sfax (`.36`).
- [ ] **V3-03 (DNS du groupe & Accès Web IPv4/IPv6)** : Tous les hôtes utilisent les DNS `BIND9` du groupe ; les clients de Sfax (IPv4) ainsi que de Tunis et Bizerte (IPv6 via DNS64/NAT64) consultent `www.byzacia.tn` / `erp.sousse.byzacia.tn` par leur nom et visualisent les données MySQL.
- [ ] **V3-04 (Supervision inter-sites)** : Le serveur Prometheus de Sfax (`203.0.113.34`) collecte en HTTP *pull* les exporters de `srv-web`, `srv-db1` et `srv-db2` à travers le FAI et les affiche dans Grafana (filtrables par site `site="sousse"`).
- [ ] **V3-05 (Consommation LDAP, NFSv4 & FTP passif depuis Sousse)** : Un utilisateur OpenLDAP ouvre une session sur `client-sousse` sans compte local, monte son répertoire NFSv4 exporté par Bizerte et effectue un dépôt/récupération FTP en mode passif.
