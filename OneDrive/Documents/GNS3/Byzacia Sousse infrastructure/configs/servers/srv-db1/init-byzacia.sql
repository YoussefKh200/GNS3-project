-- ============================================================================
-- BYZACIA AGRO — Sousse | Initialisation de la base MySQL 8 Source (srv-db1)
-- Exigences couvertes :
--   1. Base relationnelle SQL 'byzacia'
--   2. InnoDB ACID par defaut (cles etrangeres + transactions)
--   3. Choix du moteur table par table (InnoDB, MyISAM, MEMORY)
--   4. Comptes et privileges par couple 'utilisateur'@'hote' :
--      - compte applicatif 'app_byzacia' accepte uniquement depuis 172.16.0.194
--      - meme nom d'utilisateur 'gestion' avec droits differents selon l'origine
--      - compte 'repl' pour srv-db2 (172.16.0.196) et 'app_ro' lecture replique
-- ============================================================================

CREATE DATABASE IF NOT EXISTS byzacia
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE byzacia;

-- 1. Table transactionnelle principale (Moteur InnoDB - ACID)
CREATE TABLE IF NOT EXISTS lots_huile (
    id INT AUTO_INCREMENT PRIMARY KEY,
    code_lot VARCHAR(32) NOT NULL UNIQUE,
    variete VARCHAR(64) NOT NULL,
    acidite DECIMAL(4,2) NOT NULL,
    volume_litres INT NOT NULL,
    statut ENUM('En cuve', 'Conditionne', 'Expedie') NOT NULL DEFAULT 'En cuve',
    date_production DATE NOT NULL,
    cree_le TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- 2. Seconde table transactionnelle avec cle etrangere (Moteur InnoDB - ACID)
CREATE TABLE IF NOT EXISTS commandes_clients (
    id INT AUTO_INCREMENT PRIMARY KEY,
    client_nom VARCHAR(100) NOT NULL,
    pays_destination VARCHAR(64) NOT NULL,
    lot_id INT NOT NULL,
    quantite_litres INT NOT NULL,
    date_commande DATE NOT NULL,
    CONSTRAINT fk_commande_lot
        FOREIGN KEY (lot_id) REFERENCES lots_huile(id)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 3. Table d'archivage de consultation (Moteur MyISAM — demonstration moteur par table)
CREATE TABLE IF NOT EXISTS journal_visites (
    id INT AUTO_INCREMENT PRIMARY KEY,
    page_consultee VARCHAR(128) NOT NULL,
    ip_client VARCHAR(45) NOT NULL,
    date_visite TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=MyISAM;

-- 4. Table volatile d'indicateurs rapides (Moteur MEMORY — demonstration moteur par table)
CREATE TABLE IF NOT EXISTS cache_indicateurs (
    cle VARCHAR(64) PRIMARY KEY,
    valeur VARCHAR(128) NOT NULL,
    maj_le TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=MEMORY;

-- Donnees initiales metier Byzacia Agro
INSERT IGNORE INTO lots_huile (code_lot, variete, acidite, volume_litres, statut, date_production) VALUES
('LOT-2026-001', 'Chemlali Sousse Extra Vierge', 0.32, 4500, 'Conditionne', '2026-10-15'),
('LOT-2026-002', 'Chetoui Bio Reserve', 0.25, 2800, 'En cuve', '2026-11-02'),
('LOT-2026-003', 'Oueslati Premiere Pression', 0.41, 3200, 'Expedie', '2026-11-10');

INSERT IGNORE INTO commandes_clients (id, client_nom, pays_destination, lot_id, quantite_litres, date_commande) VALUES
(1, ' Méditerranée Import SARL', 'France', 1, 1200, '2026-11-18'),
(2, 'Oliva Italia SpA', 'Italie', 3, 2000, '2026-11-20');

INSERT INTO journal_visites (page_consultee, ip_client) VALUES
('/portail-initialisation', '172.16.0.194');

-- ============================================================================
-- COMPTES ET PRIVILEGES PAR COUPLE 'UTILISATEUR'@'HOTE'
-- ============================================================================

-- A. Compte de l'application Web CRUD : accepte EXCLUSIVEMENT depuis srv-web (172.16.0.194)
CREATE USER IF NOT EXISTS 'app_byzacia'@'172.16.0.194' IDENTIFIED BY 'ByzaciaApp_2026!';
GRANT SELECT, INSERT, UPDATE, DELETE ON byzacia.* TO 'app_byzacia'@'172.16.0.194';

-- B. Compte de lecture sur la replique srv-db2 depuis srv-web (replique automatiquement vers srv-db2)
CREATE USER IF NOT EXISTS 'app_ro'@'172.16.0.194' IDENTIFIED BY 'ByzaciaRO_2026!';
GRANT SELECT ON byzacia.* TO 'app_ro'@'172.16.0.194';

-- C. Demonstration du MEME nom d'utilisateur ('gestion') avec des droits differents selon l'origine :
--    1) Depuis le sous-reseau VLAN 99 ADMIN-IT local de Sousse -> Tous les droits sur byzacia
CREATE USER IF NOT EXISTS 'gestion'@'172.16.0.224/255.255.255.240' IDENTIFIED BY 'ByzaciaGest_2026!';
GRANT ALL PRIVILEGES ON byzacia.* TO 'gestion'@'172.16.0.224/255.255.255.240';

--    2) Depuis le DBA distant du site de Sfax (PAT Admin 203.0.113.36) -> Droits DML + DDL courants
CREATE USER IF NOT EXISTS 'gestion'@'203.0.113.36' IDENTIFIED BY 'ByzaciaGest_2026!';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX ON byzacia.* TO 'gestion'@'203.0.113.36';

--    3) Depuis srv-web (172.16.0.194) -> Lecture seule uniquement (SELECT)
CREATE USER IF NOT EXISTS 'gestion'@'172.16.0.194' IDENTIFIED BY 'ByzaciaGest_2026!';
GRANT SELECT ON byzacia.* TO 'gestion'@'172.16.0.194';

-- D. Compte dedie a la replication asynchrone : accepte uniquement depuis srv-db2 (172.16.0.196)
CREATE USER IF NOT EXISTS 'repl'@'172.16.0.196' IDENTIFIED BY 'ByzaciaRepl_2026!';
GRANT REPLICATION SLAVE ON *.* TO 'repl'@'172.16.0.196';

-- E. Compte local pour l'agent de supervision Prometheus mysqld_exporter
CREATE USER IF NOT EXISTS 'exporter'@'127.0.0.1' IDENTIFIED BY 'ByzaciaMon_2026!';
GRANT PROCESS, REPLICATION CLIENT, SELECT ON *.* TO 'exporter'@'127.0.0.1';

FLUSH PRIVILEGES;
