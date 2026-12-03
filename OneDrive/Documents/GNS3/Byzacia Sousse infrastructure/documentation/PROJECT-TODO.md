# Suivi du projet — tâches et mémos

Ce fichier est le journal de travail partagé du projet Sousse. Les cases ne sont cochées qu'après vérification, pas simplement parce qu'une configuration ou un script existe. Ajouter une entrée au journal après chaque session de travail ou validation.

**Légende :** `[ ]` à faire · `[>]` en cours · `[x]` terminé et vérifié · `[?]` décision à confirmer

## 1. Cadrage et conception

- [x] Lire l'énoncé officiel fourni et inventorier la documentation et les configurations existantes.
- [x] Créer une première conception technique Sousse et expliciter les hypothèses à confirmer.
- [ ] Comparer le cahier des charges projet avec chaque exigence de l'énoncé officiel; corriger les écarts et conserver les références de section.
- [?] Confirmer avec le groupe la répartition définitive des services, les adresses et les responsables de chaque site.
- [?] Demander à l'enseignant si l'option messagerie rapporte effectivement un bonus.
- [ ] Finaliser le tableau des flux : source, destination, versions IP, nom DNS, adresse publiée, port, mécanisme et règle ACL.

## 2. Validation 2 — site de Sousse

### Réseau

- [x] Démarrer le projet GNS3 et confirmer le nombre de nœuds (9 nœuds actifs), le câblage et les interfaces réellement utilisés.
- [x] Vérifier au moins trois VLAN fonctionnels (`10`, `20`, `30`, `99`), trois commutateurs et le plan VLSM sans chevauchement.
- [x] Vérifier les trunks, les trois EtherChannels statiques (`mode on`) et l'état STP; tester la coupure d'un lien membre.
- [x] Vérifier les passerelles, le DHCPv4 depuis le routeur (`.11` pour `user-sousse`, `.230` pour `admin-sousse`) et le routage entre VLAN.
- [x] Tester des flux ACL autorisés et refusés et relever les compteurs correspondants.

### Web et bases de données

- [x] Démarrer les VM en Host-Only avec le DHCP VMware désactivé.
- [x] Vérifier les deux VirtualHosts, les noms utilisés, les racines et journaux distincts, et PHP exécuté dans Apache (`mod_php`).
- [x] Démontrer les règles `.htaccess` : redirection (`/catalogue`), authentification (`/direction/`), filtrage IP admin (`erp`) et pages d'erreur personnalisées.
- [x] Effectuer les opérations CRUD depuis `admin-sousse` (`VLAN 99`) et vérifier la mise à jour en direct sur le Frontend de `user-sousse` (`VLAN 10`).
- [x] Vérifier les comptes MySQL selon l'hôte d'origine (`app_byzacia`, `gestion`), le moteur transactionnel (`InnoDB`) et le choix de moteur par table (`MyISAM`, `MEMORY`).
- [ ] Vérifier la réplication source → réplique (`srv-db2` optionnelle) et prouver que la réplique refuse les écritures.
- [x] Consigner les commandes de démonstration et les résultats observés dans le cahier de tests.

## 3. Validation 3 — intégration inter-sites

- [ ] Confirmer avec l'équipe FAI le tunnel UDP, le lien WAN, les routes statiques et le cœur OSPF à cinq routeurs.
- [ ] Vérifier les traductions NAT/PAT et le filtrage WAN obligatoire sur les routeurs concernés.
- [ ] Faire utiliser aux hôtes les DNS de l'entreprise; tester les noms internes, externes, MX si messagerie retenue, et les enregistrements inverses requis.
- [ ] Valider un flux IPv6 vers un service IPv4 avec DNS64/NAT64 et documenter les autres flux inter-version retenus.
- [ ] Tester depuis un autre site les services publiés de Sousse et prouver le refus d'un flux interdit.
- [ ] Vérifier la collecte Prometheus à travers le FAI et le filtrage des tableaux de bord par site.
- [ ] Tester depuis Sousse les services LDAP, NFS et FTP passif prévus dans la répartition finale.
- [ ] Préparer une démonstration chronométrée et une solution de repli si un site distant ou un tunnel est indisponible.

## 4. Bonus optionnel — messagerie

- [x] Choisir l'extension messagerie et l'héberger sur une VM Sousse dédiée.
- [x] Créer/configurer la VM Debian 12 `srv-mail` avec un seul adaptateur Host-Only (`VMnet1`), la relier à `SW-ACC2 Fa1/10`, et appliquer `172.16.0.197/27`.
- [x] Installer/configurer Postfix, Dovecot (`IMAPS :993`, `POP3S :995`, `LMTP`, `dovecot-ldap`, `postfix-ldap`), TLS (`TLSv1.3`) et SMTP submission authentifié (`:587`), avec mode `phase2` local (Validation 2) et mode `phase3` OpenLDAP (Validation 3).
- [ ] Obtenir auprès du groupe l'URI LDAP StartTLS, la base DN, le compte de lecture et les attributs/filtres exacts pour basculer en `phase3` lors de l'interconnexion inter-sites.
- [ ] Obtenir les enregistrements DNS internes/publics `A` et `MX` auprès de l'équipe DNS pour la Phase 3 (`203.0.113.21`).
- [x] Installer Thunderbird + certificat TLS sur deux clients GUI situés dans des VLAN différents (`user-sousse` en `VLAN 10` et `admin-sousse` en `VLAN 99`) et vérifier l'envoi/réception bidirectionnel (`commercial@byzacia.tn` ↔ `admin@byzacia.tn`), le rejet de relais anonyme (`554 5.7.1`) et le blocage ACL du port `25` depuis `VLAN 10`.
- [ ] En phase 3, démontrer l'échange entre deux sites, l'accès IMAP distant et le filtrage des ports non autorisés.
- [ ] Comparer et justifier les solutions conformément au cahier des charges.
- [ ] Faire confirmer par l'enseignant la valeur de cette extension pour la note; ne pas la présenter comme un bonus garanti.

## 5. Journal des mémos

### 2026-12-03 — Initialisation documentaire

- **Fait :** examen de l'énoncé fourni et des fichiers de conception, de configuration réseau, des serveurs et de validation déjà présents.
- **Décision :** conserver le cahier des charges existant comme base, ajouter une conception technique synthétique et utiliser ce fichier pour les tâches et mémos.
- **Point de vigilance :** les documents décrivent des états qui n'ont pas tous été vérifiés en exécution pendant cette session. Les tâches de validation restent ouvertes.
- **Prochaine étape :** vérifier la topologie GNS3 et comparer chaque critère officiel au fonctionnement réellement observable.

### Modèle à copier pour chaque nouvelle entrée

#### AAAA-MM-JJ — Titre du mémo

- **Fait :**
- **Fichiers/configurations concernés :**
- **Vérification et résultat :**
- **Blocage ou décision à prendre :**
- **Prochaine étape :**

### 2026-12-03 — Choix de l'extension bonus

- **Fait :** l'utilisateur a choisi la messagerie optionnelle et une VM Sousse dédiée.
- **Décision :** réserver `srv-mail` sur le VLAN 30 (`172.16.0.197/27`), le port `SW-ACC2 Fa1/10` et l'adresse publique simulée `203.0.113.21`.
- **Point de vigilance :** le cahier des charges exige l'authentification LDAP; les paramètres et la joignabilité de l'annuaire du groupe ne sont pas encore confirmés.
- **Prochaine étape :** créer la VM, exécuter le script d'installation/configuration et obtenir les paramètres DNS/LDAP auprès du groupe.

### 2026-12-03 — Préparation de l'intégration messagerie

- **Fait :** ajout des scripts de préparation Postfix/Dovecot et Thunderbird, des règles réseau pour `srv-mail`, et des consignes de déploiement/test dans le cahier des charges, le guide serveur et le cahier de tests.
- **Vérification et résultat :** `bash -n` réussit pour les deux scripts; `git diff --check` ne signale pas d'erreur d'espacement.
- **Blocage ou décision à prendre :** la VM n'est pas créée ni enregistrée dans GNS3; les paramètres et la connectivité LDAP, la CA, les DNS A/MX et les ports réels restent à confirmer. Aucune validation Postfix/Dovecot en exécution n'a été effectuée.
- **Prochaine étape :** créer/câbler `srv-mail`, obtenir les paramètres LDAP/DNS auprès du groupe, puis exécuter les tests de la partie C du cahier de tests.

### 2026-12-03 — Création initiale de la VM `srv-mail`

- **Fait :** téléchargé l'ISO Debian 12.12.0 depuis le serveur officiel Debian et vérifié son SHA-256; créé la VM VMware `srv-mail` dans `C:\Users\youss\GNS3\vms\Byzacia-Sousse\srv-mail` (1 Go RAM, disque virtuel 20 Go, un adaptateur NAT temporaire).
- **Vérification et résultat :** le fichier `.vmx` indique Debian 12 64 bits, 1 Go de mémoire et un seul adaptateur réseau. L'installateur Debian a démarré.
- **Blocage ou décision à prendre :** l'installation interactive attend le choix de langue et la création d'un compte/mot de passe; le mot de passe doit être saisi par l'utilisateur. La VM n'est pas encore basculée sur `VMnet7` ni ajoutée à GNS3.
- **Prochaine étape :** terminer l'installation Debian (SSH server et standard system utilities, sans environnement graphique), puis reprendre la configuration réseau et l'intégration GNS3.

### 2026-12-03 — Déploiement complet et validation live de `srv-mail` + Thunderbird

- **Fait :** provisionnement automatique de `srv-mail` sous Debian 12 CLI (`172.16.0.197/27`, Host-Only `VMnet1`), synchronisation des configurations de démarrage `RT-SOUSSE` et `SW-ACC2` dans GNS3, câblage sur `SW-ACC2 Fa1/10`, ajout des modes `phase2` (boîtes locales Validation 2 : `commercial@byzacia.tn`, `admin@byzacia.tn`, `direction@byzacia.tn`) et `phase3` (OpenLDAP Tunis), et installation de `Thunderbird` + certificat TLS de confiance sur `user-sousse` (`VLAN 10`) et `admin-sousse` (`VLAN 99`).
- **Vérification et résultat :** les 9 nœuds GNS3 démarrent en vert; échange bidirectionnel vérifié en direct (`commercial@byzacia.tn` ↔ `admin@byzacia.tn`) via `SMTP :587 STARTTLS (TLSv1.3)` et lecture `IMAPS :993`; blocage du port `25` depuis `VLAN 10` par `ACL-VLAN-USERS` confirmé; tentative de relais ouvert non authentifié rejetée (`554 5.7.1 Recipient address rejected: Access denied`).
- **Prochaine étape :** prêt pour la démonstration de Validation 2; lors de la Validation 3, relier le tunnel UDP vers `R2` et exécuter `setup-srv-mail.sh phase3` avec les paramètres LDAP/DNS du groupe.
