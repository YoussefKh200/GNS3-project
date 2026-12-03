# Cahier de Tests et Scénario de Démonstration — Site de Sousse

Ce document fournit le protocole de démonstration du socle existant (4 VM) et décrit séparément l'extension optionnelle de messagerie. La VM mail bonus n'est pas encore présente dans la topologie GNS3 et doit être créée avant sa démonstration.
- **Sur le commutateur `SW-ACC1` (même switch côté postes) :**
  - **`user-sousse`** (`Fa1/5` — `VLAN 10 COMMERCIAL` — DHCP `172.16.0.11/25`) : **Accès Frontend uniquement** (`portail.sousse.byzacia.tn`).
  - **`admin-sousse`** (`Fa1/8` — `VLAN 99 ADMIN-IT` — DHCP `172.16.0.230/28`) : **Accès complet à tout** (Frontend + Panneau Admin ERP CRUD + Console SGBD Web + SSH sur tous les équipements + MySQL `3306` direct).
- **Sur le commutateur `SW-ACC2` (même switch côté serveurs — `VLAN 30 SERVEURS`) :**
  - **`srv-web`** (`Fa1/5` — `172.16.0.194/27`) : Serveur Web `Apache2 + mod_php` (Frontend + Backend Admin protégé par `.htaccess`).
  - **`srv-sgbd`** (`Fa1/6` — `172.16.0.195/27`) : Serveur Base de données `MySQL 8.4` (`InnoDB` ACID + moteurs `MyISAM`/`MEMORY` + comptes `'user'@'host'`).

---

## PARTIE A — Démonstration Validation 2 (Semaine 6 — Intra-Site)

### Étape 1 — Réseau : VLAN, Spanning Tree & Agrégation EtherChannel
**Sur `SW-CORE` et `SW-ACC1` :**
```ios
show vlan-switch brief
show etherchannel summary
show interfaces trunk
show spanning-tree vlan 10
```
- **Ce qu'on montre :**
  - `SW-ACC1` héberge à la fois `Fa1/5` dans `VLAN 10` (`user-sousse`) et `Fa1/8` dans `VLAN 99` (`admin-sousse`).
  - `SW-ACC2` héberge à la fois `Fa1/5` (`srv-web`) et `Fa1/6` (`srv-sgbd`) dans `VLAN 30`.
  - Les Port-channels `Po1(SU)`, `Po2(SU)` et `Po3(SU)` sont agrégés `(P)` et `SW-CORE` est **Root Bridge** (`Priority 4096`).

### Étape 2 — Adressage Dynamique DHCPv4 sur `user-sousse` et `admin-sousse`
**Sur `RT-SOUSSE` :**
```ios
show ip dhcp binding
show ip interface brief
```
- `user-sousse` (`VLAN 10`) reçoit automatiquement **`172.16.0.11/25`** (passerelle `172.16.0.1`).
- `admin-sousse` (`VLAN 99`) reçoit automatiquement **`172.16.0.230/28`** (passerelle `172.16.0.225`).

### Étape 3 — Preuve « Utilisateur = Frontend uniquement » (`user-sousse` — `VLAN 10`)
Dans l'onglet VMware **`client-sousse`** (`user-sousse`, `admin` / `byzacia2026`) :
1. **Ouvrir le Frontend (`http://portail.sousse.byzacia.tn/`)** :
   - **Aucun lien d'administration** (`ERP`, `Console SQL` ou `/direction/`) n'apparaît à l'écran : l'utilisateur ne voit que ce à quoi il a droit.
   - Montrer les fonctionnalités métiers en direct : **KPI de récolte MySQL**, **recherche/filtrage par variété ou statut**, **modale Certificat de Traçabilité**, **Simulateur de Conditionnement Export**, et redirection `.htaccess` `http://portail.sousse.byzacia.tn/catalogue` (`302` vers `#catalogue`).
2. **Taper manuellement `http://erp.sousse.byzacia.tn/` ou `http://erp.sousse.byzacia.tn/sql.php` dans la barre d'adresse** :
   - **Accès Refusé (`HTTP 403`)** avec page personnalisée Byzacia Agro expliquant que le backend est réservé au `VLAN 99`.
3. **Dans le terminal de `user-sousse` (tests réseau bloqués par ACL sur `RT-SOUSSE`)** :
   ```bash
   ssh -o ConnectTimeout=3 admin@172.16.0.194      # BLOQUÉ par ACL-VLAN-USERS
   nc -zv -w 3 172.16.0.195 3306                   # BLOQUÉ par ACL-VLAN-USERS
   ping -c 2 -W 1 172.16.0.230                     # BLOQUÉ (isolation VLAN 99)
   ```
4. **Sur `RT-SOUSSE`**, montrer les compteurs `permit` et `deny` :
   ```ios
   show ip access-lists ACL-VLAN-USERS
   ```

### Étape 4 — Preuve « Administrateur = Accès Complet à Tout » (`admin-sousse` — `VLAN 99`)
Dans l'onglet VMware **`admin-sousse`** (`admin` / `byzacia2026`, reliée au **même switch `SW-ACC1`**) :
1. **Ouvrir `http://portail.sousse.byzacia.tn/`** :
   - Le ruban supérieur noir & or s'affiche automatiquement : **`Poste Administrateur IT détecté (VLAN 99 · 172.16.0.230)`** avec les boutons d'accès direct (**Panneau Admin ERP & CRUD**, **Console SGBD Web**, **Espace Direction**).
2. **Ouvrir le Panneau Admin ERP (`http://erp.sousse.byzacia.tn/`)** :
   - **Accès Autorisé (`200 OK`)** !
   - Effectuer les **4 opérations CRUD** :
     - **Create** : Ajouter un lot `LOT-DEMO-ADMIN` → rafraîchir le navigateur de **`user-sousse`** à côté : la nouvelle carte produit apparaît en direct sur le Frontend !
     - **Update** : Modifier le volume ou le statut du lot → mis à jour en direct sur le Frontend de `user-sousse`.
     - **Delete** : Supprimer `LOT-DEMO-ADMIN` (et tenter de supprimer `LOT-2026-001` pour montrer la protection `FOREIGN KEY` `InnoDB`).
   - Observer en bas du panneau Admin : les **moteurs par table (`InnoDB`, `MyISAM`, `MEMORY`)** et le **journal en direct des visites Frontend (`journal_visites`)** montrant l'IP `172.16.0.11` de `user-sousse` !
3. **Ouvrir la Console SGBD Web (`http://erp.sousse.byzacia.tn/sql.php`)** :
   - Exécuter directement une requête SQL sur `srv-sgbd` depuis Firefox.
4. **Dans le terminal de `admin-sousse` (accès SSH & MySQL direct autorisés depuis `VLAN 99`)** :
   ```bash
   # Connexion SQL directe au SGBD (srv-sgbd 172.16.0.195) avec tous les droits :
   mysql -h 172.16.0.195 -u gestion -p'ByzaciaGest_2026!' byzacia -e "SHOW TABLES; SELECT * FROM lots_huile;"

   # Connexion SSH directe aux serveurs et au routeur :
   ssh admin@172.16.0.194 "sudo apache2ctl -S"
   ssh admin@172.16.0.195 "sudo mysql -e \"SELECT User, Host FROM mysql.user WHERE User IN ('app_byzacia','gestion');\""
   ssh admin@172.16.0.225
   ```
   *(Mot de passe SSH des VM : `byzacia2026` · Mot de passe SSH de `RT-SOUSSE` : `ByzaciaAdmin#2026`)*

---

## PARTIE B — Validation Finale (Janvier 2027 — Inter-Sites)
1. Relier `RT-SOUSSE Gi0/0` au tunnel UDP vers `R2` (`203.0.113.133/30`) et exécuter `sudo bash /home/admin/servers/client-sousse/setup-client-sousse.sh phase3` sur `user-sousse` et `admin-sousse`.
2. Vérifier `show ip nat translations` (`203.0.113.18` ↔ `srv-web .194`, `203.0.113.19` ↔ `srv-sgbd .195`, `203.0.113.21` ↔ `srv-mail .197` si le bonus est installé, et PAT `203.0.113.17` pour `user-sousse` & `admin-sousse`) et `show ip access-lists DENY_PRIVATE_IP`.

## PARTIE C — Démonstration bonus messagerie (`srv-mail` — `172.16.0.197/27`)

> `srv-mail` est déployée sous Debian 12 en Host-Only (`VMnet1`), reliée à **`SW-ACC2 Fa1/10`** (`VLAN 30`), avec **Postfix** (`:25`, `:587` STARTTLS) + **Dovecot** (`IMAPS :993`, `POP3S :995`, `LMTP`). En **Validation 2 (intra-site)**, le mode `phase2` fournit les boîtes locales `commercial@byzacia.tn` (`VLAN 10`) et `admin@byzacia.tn` (`VLAN 99`) conformément à `livrable.txt`; en **Validation 3**, `sudo bash setup-srv-mail.sh phase3` bascule l'authentification sur l'annuaire OpenLDAP de Tunis (`203.0.113.6`).

### Étape 1 — Vérifier le service et la sécurité sur `srv-mail`

```bash
sudo bash /home/admin/servers/srv-mail/setup-srv-mail.sh test commercial@byzacia.tn
sudo postfix check
sudo doveconf -n
sudo ss -lntp | grep -E ':(25|587|993|995)\b'
sudo postconf -h smtpd_relay_restrictions
```

### Étape 2 — Démontrer l'envoi/réception entre deux VLAN (`VLAN 10` ↔ `VLAN 99`)

`Thunderbird` et le certificat TLS `/etc/ssl/byzacia/mail.crt` sont déjà préinstallés sur **`user-sousse`** (`VLAN 10`) et **`admin-sousse`** (`VLAN 99`) :

| Poste | Compte Mail (Validation 2) | Mot de passe | Serveur Entrant (IMAPS) | Serveur Sortant (Submission) |
|---|---|---|---|---|
| **`user-sousse` (`VLAN 10`)** | `commercial@byzacia.tn` | `ByzaciaMail2026!` | `mail.sousse.byzacia.tn` · `993` (`SSL/TLS`) | `mail.sousse.byzacia.tn` · `587` (`STARTTLS`) |
| **`admin-sousse` (`VLAN 99`)** | `admin@byzacia.tn` | `ByzaciaMail2026!` | `mail.sousse.byzacia.tn` · `993` (`SSL/TLS`) | `mail.sousse.byzacia.tn` · `587` (`STARTTLS`) |

Vous pouvez également démontrer en direct en ligne de commande (ou dans Thunderbird) :
1. **Envoi authentifié `TLSv1.3` depuis `user-sousse` (`VLAN 10`) → `admin@byzacia.tn` (`VLAN 99`)** :
   ```bash
   swaks --server mail.sousse.byzacia.tn:587 --tls --auth PLAIN \
     --auth-user "commercial@byzacia.tn" --auth-password "ByzaciaMail2026!" \
     --from "commercial@byzacia.tn" --to "admin@byzacia.tn" \
     --header "Subject: Test Sousse VLAN 10" --body "Message envoye depuis VLAN 10"
   ```
2. **Lecture IMAPS `:993` sur `admin-sousse` (`VLAN 99`)** :
   ```bash
   curl -s --url "imaps://mail.sousse.byzacia.tn:993/INBOX;UID=1" --user "admin@byzacia.tn:ByzaciaMail2026!"
   ```
3. **Preuve anti-relais ouvert (`554 5.7.1 Access denied`) & filtrage ACL port `25` depuis `VLAN 10`** :
   ```bash
   nc -zv -w 2 172.16.0.197 25   # BLOQUÉ par ACL-VLAN-USERS sur RT-SOUSSE
   swaks --server mail.sousse.byzacia.tn:587 --tls --from intrus@ext.org --to cible@ailleurs.com # REJETÉ 554 5.7.1
   ```

### Étape 3 — Vérifier DNS, ACL et publication en phase 3

- En phase 2, vérifier la résolution du nom et les connexions TLS depuis les deux VLAN : `getent hosts mail.sousse.byzacia.tn`, `openssl s_client -connect mail.sousse.byzacia.tn:993 -servername mail.sousse.byzacia.tn` et `openssl s_client -starttls smtp -connect mail.sousse.byzacia.tn:587 -servername mail.sousse.byzacia.tn`.
- Montrer sur `RT-SOUSSE` `show ip access-lists ACL-PROTECT-SERVEURS` et les traductions NAT; seules les sessions de test autorisées vers `172.16.0.197` doivent réussir.
- En phase 3, l'équipe DNS doit publier l'enregistrement A interne/externe et le MX du domaine, et l'équipe réseau doit valider l'adresse simulée `203.0.113.21`. Vérifier ensuite `dig A mail.sousse.byzacia.tn`, `dig MX byzacia.tn` et la réception SMTP depuis l'extérieur autorisé.
