# Conception technique — Byzacia Agro, site de Sousse

**Version :** 0.1 — document de travail  
**Périmètre :** site IPv4 de Sousse et ses interfaces avec les autres sites  
**Statut :** conception initiale basée sur le cahier des charges officiel et les fichiers présents dans le dépôt. La présence d'une configuration ne prouve pas qu'elle a été testée en fonctionnement.

## 1. Objectif et périmètre

Concevoir le site de Sousse, filiale IPv4 de Byzacia Agro, pour héberger les applications Web et leurs bases de données, tout en permettant leur consommation depuis un autre VLAN puis, en phase finale, depuis les autres sites au travers du FAI Atlas Telecom.

Le projet doit être réalisé sous GNS3. Les machines Linux sont exécutées sous VMware et restent connectées en Host-Only lors de la validation finale; leur trafic vers l'extérieur passe par la topologie GNS3.

Le cahier des charges officiel reste la référence pour les exigences. Le [cahier des charges projet](./CAHIER-DES-CHARGES.md) les détaille pour Sousse; les choix ci-dessous décrivent une conception de travail et doivent être confirmés avec le groupe lorsque leur portée dépasse ce site.

## 2. Architecture proposée

```mermaid
flowchart LR
    R2["FAI Atlas Telecom<br/>routeur R2"]
    RT["RT-SOUSSE<br/>routage inter-VLAN, DHCPv4, ACL"]
    CORE["SW-CORE"]
    A1["SW-ACC1"]
    A2["SW-ACC2"]
    USER["Postes utilisateurs<br/>VLAN 10 / VLAN 20"]
    ADMIN["Postes d'administration<br/>VLAN 99"]
    WEB["srv-web<br/>Apache + PHP"]
    DB1["srv-db1<br/>MySQL source"]
    DB2["srv-db2<br/>MySQL réplique en lecture"]
    MAIL["srv-mail (option bonus)<br/>Postfix + Dovecot"]

    R2 -. "Tunnel UDP / WAN — phase 3" .- RT
    RT -- "Trunk 802.1Q" --- CORE
    CORE == "EtherChannel Po1" == A1
    CORE == "EtherChannel Po2" == A2
    A1 == "EtherChannel Po3" == A2
    A1 --- USER
    A1 --- ADMIN
    A2 --- WEB
    A2 --- DB1
    A2 --- DB2
    A2 --- MAIL
```

Le routeur `RT-SOUSSE` assure le routage inter-VLAN (router-on-a-stick), le DHCPv4, les ACL et, en phase 3, le routage WAN et les traductions d'adresses. Trois commutateurs fournissent la segmentation et les liaisons redondantes. Les liens agrégés configurés en `channel-group ... mode on` sont des EtherChannels statiques, sans négociation LACP/PAgP. STP complète la topologie redondante en empêchant les boucles.

Cette redondance concerne les liaisons LAN; elle ne constitue pas une redondance de routeur ou de FAI.

## 3. Segmentation et adressage de Sousse

Le plan existant découpe le bloc privé `172.16.0.0/22` ainsi :

| VLAN | Fonction | Sous-réseau | Passerelle | Attribution prévue |
|---:|---|---|---|---|
| 10 | Commercial / utilisateurs | `172.16.0.0/25` | `172.16.0.1` | DHCPv4 |
| 20 | Direction | `172.16.0.128/26` | `172.16.0.129` | DHCPv4 |
| 30 | Serveurs | `172.16.0.192/27` | `172.16.0.193` | Adresses statiques |
| 99 | Administration IT | `172.16.0.224/28` | `172.16.0.225` | DHCPv4 et adresses réseau réservées |
| 999 | VLAN natif / ports inutilisés | Aucun | Aucune | Pas de routage |

Les VLAN 10, 20, 30 et 99 sont les réseaux fonctionnels; le VLAN 999 ne remplace pas l'exigence d'au moins trois VLAN fonctionnels. Les passerelles et sous-réseaux doivent rester cohérents entre les routeurs, les commutateurs, les VM, les pools DHCP et les ACL.

## 4. Services et dépendances

| Site / rôle | Service | Utilisation prévue par Sousse | Statut de conception |
|---|---|---|---|
| Sousse | Apache avec PHP intégré | Portail et application métier hébergés par nom | Présent dans le dépôt; validation fonctionnelle à consigner |
| Sousse | MySQL source et réplique en lecture | CRUD de l'application, comptes par hôte d'origine et réplication | Présent dans le dépôt; validation fonctionnelle à consigner |
| Sousse | Messagerie Postfix + Dovecot sur `srv-mail` | SMTP inter-MTA, SMTP submission authentifié, IMAP/POP3 sur TLS | Extension bonus choisie; VM et annuaire à préparer |
| Tunis / autre site IPv6 | DNS d'entreprise, DNS64 et annuaire LDAP | Résolution des services et identités centralisées en phase 3 | Répartition indiquée dans les documents projet; à confirmer avec les responsables des sites |
| Sfax | Supervision Prometheus/Grafana | Collecte des métriques Sousse et tableau de bord en phase 3 | Répartition indiquée dans les documents projet; à confirmer |
| Bizerte / autre site IPv6 | NFS et FTP | Partage et transfert de fichiers consommés par Sousse en phase 3 | Répartition indiquée dans les documents projet; à confirmer |
| Au choix du groupe | Messagerie | Service optionnel du cahier des charges officiel | Candidat au bonus; aucun barème de bonus explicite dans l'énoncé |

L'accès inter-sites aux services Sousse doit utiliser les adresses publiées dans le sous-bloc attribué au site, et non les adresses privées directement. Les ACL doivent limiter les flux aux clients et ports nécessaires.

## 5. Adressage WAN et interopérabilité

Les documents du projet proposent le bloc de documentation `203.0.113.16/28` pour les adresses publiques simulées de Sousse et le lien point-à-point `203.0.113.132/30` (`R2` : `.133`, `RT-SOUSSE` : `.134`). La configuration locale utilise `.17` pour le PAT, `.18` pour publier le Web, `.19` pour le SGBD et `.21` pour le serveur mail bonus. Le serveur mail utilise `172.16.0.197/27` sur le VLAN 30.

Les plages `203.0.113.0/24` et `2001:db8::/32` sont réservées à la documentation : elles ne sont pas des adresses Internet publiques réellement routables. Elles représentent le plan fictif du projet dans GNS3.

Le cœur Atlas Telecom doit rester IPv4 et respecter `R = N + 1`; pour quatre sites d'entreprise, le cœur comporte donc cinq routeurs en maillage complet avec OSPF. Le routeur `R2-FAI-MOCK` du dépôt est un équipement de test local, pas le cœur FAI complet.

Pour chaque flux IPv4/IPv6, le groupe devra indiquer le client, le service, les versions IP aux extrémités, l'adresse publiée et le mécanisme retenu (NAT, NAT64/DNS64 ou tunnel). En particulier, l'accès IPv6 vers les services IPv4 de Sousse nécessite un mécanisme NAT64/DNS64 cohérent; son emplacement et sa configuration sont à coordonner avec l'équipe FAI/DNS. Les autres flux inter-version ne sont pas considérés comme réalisés tant que le groupe n'a pas choisi et testé leur mécanisme.

## 6. Stratégie de validation

### Phase 2 — validation locale du site

1. Démarrer la topologie GNS3 et les VM en Host-Only.
2. Vérifier les VLAN, les trunks, les trois commutateurs, STP et les EtherChannels.
3. Vérifier le DHCPv4 et le routage inter-VLAN.
4. Depuis un client dans un VLAN différent du serveur, accéder aux VirtualHosts par leur nom et démontrer le fonctionnement de PHP et des fichiers `.htaccess`.
5. Effectuer un scénario CRUD puis vérifier les privilèges MySQL, les moteurs de stockage et la réplication en lecture seule.
6. Démontrer au moins un flux inter-VLAN autorisé et un flux refusé, avec les compteurs d'ACL.

### Phase 3 — intégration inter-sites

1. Relier Sousse au FAI par le tunnel UDP et vérifier le routage.
2. Appliquer le filtrage WAN obligatoire et valider les traductions/publications.
3. Utiliser les DNS de l'entreprise; vérifier la résolution interne/externe et les cas IPv4/IPv6 retenus.
4. Consommer les services requis depuis un autre site et prouver qu'un flux non autorisé est refusé.
5. Présenter les preuves de supervision, d'annuaire, de fichiers et de transfert selon la répartition finale du groupe.

## 7. Décisions à confirmer

- Confirmer avec l'équipe les services effectivement hébergés par chaque site et les adresses publiques attribuées.
- Confirmer avec les responsables DNS/FAI le mécanisme exact et l'emplacement du NAT64/DNS64 ainsi que les autres flux entre versions IP.
- Confirmer que le FAI complet comporte cinq routeurs en maillage et que le tunnel UDP de Sousse est compatible avec son plan d'adressage.
- Vérifier si la validation locale utilise un vrai DNS local ou une résolution temporaire de test; ne pas confondre cette méthode avec l'obligation DNS de la validation finale.
- Confirmer avec l'enseignant si le service de messagerie optionnel donne des points supplémentaires. L'énoncé le qualifie d'optionnel, mais ne définit pas de bonus chiffré.
- Confirmer que l'annuaire LDAP et son attribut `mail` sont accessibles pendant la validation locale; l'annuaire central prévu à Tunis n'est pas joignable si la phase 2 isole chaque site du FAI.
- Faire publier par les responsables DNS le MX de l'entreprise et l'enregistrement A interne/public de `mail.sousse.byzacia.tn`; configurer StartTLS et fournir une autorité de certification de confiance aux services LDAP.
- Distinguer les choix de conception, les configurations présentes et les comportements réellement démontrés; actualiser ce document après chaque validation.
