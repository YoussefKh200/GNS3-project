# Configurations Réseau — Site de Sousse (`configs/network/`)

Ce dossier contient les configurations de référence du site de **Sousse** (`RT-SOUSSE`, `SW-CORE`, `SW-ACC1`, `SW-ACC2`), déjà **préchargées automatiquement** dans le projet GNS3 [Byzacia Sousse infrastructure.gns3](../../Byzacia%20Sousse%20infrastructure.gns3).

---

## 1. Équipements et Images utilisées (100 % natif GNS3 Windows)

| Équipement | Plateforme GNS3 | Image IOS | Cartes / Modules |
|---|---|---|---|
| `RT-SOUSSE` | Cisco `c7200` | `c7200-adventerprisek9-mz.153-3.XB12.image` | Slot 0 : `C7200-IO-GE-E` (`Gi0/0` WAN) · Slot 1 : `PA-GE` (`Gi1/0` Trunk LAN) |
| `SW-CORE` | Cisco `c3725` EtherSwitch | `c3725-adventerprisek9-mz.124-15.T14.image` | Slot 1 : `NM-16ESW` (`Fa1/0`..`Fa1/15`) + `disk0: 16 Mo` (`vlan.dat` persistant) |
| `SW-ACC1` | Cisco `c3725` EtherSwitch | `c3725-adventerprisek9-mz.124-15.T14.image` | Slot 1 : `NM-16ESW` (`Fa1/0`..`Fa1/15`) + `disk0: 16 Mo` (`vlan.dat` persistant) |
| `SW-ACC2` | Cisco `c3725` EtherSwitch | `c3725-adventerprisek9-mz.124-15.T14.image` | Slot 1 : `NM-16ESW` (`Fa1/0`..`Fa1/15`) + `disk0: 16 Mo` (`vlan.dat` persistant) |
| `R2-FAI-MOCK` *(opt.)* | Cisco `c7200` | `c7200-adventerprisek9-mz.153-3.XB12.image` | Bouchon local pour tester la Phase 3 (NAT `.18/.19/.20`, `.21` mail bonus si déployé, DBA `.36`, Supervision `.34`) |

> **Initialisation automatique au 1er démarrage :** Les `startup-config` intègrent un applet EEM (`BOOT_INIT_VLANS` / `BOOT_SSH_KEYS`) qui s'exécute automatiquement lors du tout premier boot pour créer `vlan.dat` (`10, 20, 30, 99, 999` en `vtp transparent`), générer les clés RSA SSHv2 et sauvegarder en NVRAM.

---

## 2. Matrice de câblage exacte du projet GNS3

| Équipement A : Port | Équipement B : Port | Rôle / VLAN |
|---|---|---|
| `RT-SOUSSE : Gi0/0` | Tunnel UDP FAI (`R2`) / `R2-FAI-MOCK : Gi0/0` | Lien WAN `203.0.113.132/30` (`.134` ↔ `.133`) |
| `RT-SOUSSE : Gi1/0` | `SW-CORE : Fa1/0` | Trunk 802.1Q (`10,20,30,99`, natif `999`) |
| `SW-CORE : Fa1/1` & `Fa1/2` | `SW-ACC1 : Fa1/1` & `Fa1/2` | **`Port-channel1`** (`mode on`, 2 × 100M, Trunk `10,20,30,99`) |
| `SW-CORE : Fa1/3` & `Fa1/4` | `SW-ACC2 : Fa1/1` & `Fa1/2` | **`Port-channel2`** (`mode on`, 2 × 100M, Trunk `10,20,30,99`) |
| `SW-ACC1 : Fa1/3` & `Fa1/4` | `SW-ACC2 : Fa1/3` & `Fa1/4` | **`Port-channel3`** (`mode on`, 2 × 100M, Trunk `10,20,30,99`) |
| `SW-ACC1 : Fa1/5` | **VM `client-sousse`** (`Host-Only VMnet2`) | Accès **`VLAN 10`** (`COMMERCIAL` — DHCP) |
| `SW-ACC1 : Fa1/6` | `VPCS-COMMERCIAL` *(déjà câblé)* | Accès **`VLAN 10`** (`COMMERCIAL` — DHCP) |
| `SW-ACC1 : Fa1/7` | `VPCS-DIRECTION` *(déjà câblé)* | Accès **`VLAN 20`** (`DIRECTION` — DHCP) |
| `SW-ACC1 : Fa1/8` | Libre (2e poste `DIRECTION`) | Accès **`VLAN 20`** (`DIRECTION` — DHCP) |
| `SW-ACC2 : Fa1/5` | **VM `srv-web`** (`Host-Only VMnet3`) | Accès **`VLAN 30`** (`172.16.0.194/27`) |
| `SW-ACC2 : Fa1/6` | **VM `srv-db1`** (`Host-Only VMnet4`) | Accès **`VLAN 30`** (`172.16.0.195/27`) |
| `SW-ACC2 : Fa1/7` | **VM `srv-db2`** (`Host-Only VMnet5`, si utilisée) | Accès **`VLAN 30`** (`172.16.0.196/27`) |
| `SW-ACC2 : Fa1/8` | `VPCS-ADMIN-IT` *(déjà câblé)* | Accès **`VLAN 99`** (`ADMIN-IT` — DHCP) |
| `SW-ACC2 : Fa1/9` | **VM Admin** (`Host-Only VMnet6`, si utilisée) | Accès **`VLAN 99`** (`ADMIN-IT`) |
| `SW-ACC2 : Fa1/10` | **VM `srv-mail`** (`Host-Only VMnet7`) | Accès **`VLAN 30`** (`172.16.0.197/27`) |

---

## 3. Commandes de vérification devant le jury (`NM-16ESW` & `c7200`)

### Sur `SW-CORE`, `SW-ACC1`, `SW-ACC2`
> Attention : sur module `NM-16ESW`, la commande d'affichage des VLAN est **`show vlan-switch brief`** (et non `show vlan brief`).

```ios
show vlan-switch brief
show etherchannel summary
show interfaces trunk
show spanning-tree vlan 10
```
- `show etherchannel summary` → `Po1(SU) Fa1/1(P) Fa1/2(P)`, `Po2(SU)`, `Po3(SU)`.
- `show spanning-tree vlan 10` sur `SW-CORE` → `This bridge is the root` (`Priority 4096`).

### Sur `RT-SOUSSE`
```ios
show ip interface brief
show ip dhcp binding
show ip route
show ip access-lists
show ip nat translations
```

### Sur `VPCS-COMMERCIAL`, `VPCS-DIRECTION`, `VPCS-ADMIN-IT` (test immédiat sans VM)
```text
ip dhcp
show ip
ping 172.16.0.193
ping 172.16.0.225
```
*(Depuis `VPCS-COM` ou `VPCS-DIR`, `ping 172.16.0.225` est **bloqué** par `ACL-VLAN-USERS` et incrémente le compteur `deny ip any 172.16.0.224 0.0.0.15`, tandis que `ping 172.16.0.193` réussit et incrémente `permit icmp` !)*
