-- Seconde Vie (Groupe 6) : création complète de la base
-- Attention : efface la base seconde_vie si elle existe, puis la recrée.
-- À lancer depuis le dossier sql :
--   mysql -u <utilisateur> -p --abort-source-on-error --default-character-set=utf8mb4 -e "SOURCE 00_executer_tout.sql"
-- Base en ligne déjà créée par l'hébergeur : importer seulement 01, 02, 03 et 04.

DROP DATABASE IF EXISTS seconde_vie;
CREATE DATABASE seconde_vie CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE seconde_vie;

SOURCE 01_tables.sql;
SOURCE 02_triggers.sql;
SOURCE 03_vues.sql;
SOURCE 04_donnees.sql;

-- Résultat attendu : 26 tables, 4 vues, 3 triggers, 17 productions
SELECT (SELECT COUNT(*) FROM information_schema.TABLES   WHERE TABLE_SCHEMA = DATABASE() AND TABLE_TYPE = 'BASE TABLE') AS nb_tables,
       (SELECT COUNT(*) FROM information_schema.VIEWS    WHERE TABLE_SCHEMA = DATABASE()) AS nb_vues,
       (SELECT COUNT(*) FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA = DATABASE()) AS nb_triggers,
       (SELECT COUNT(*) FROM production) AS nb_productions;
