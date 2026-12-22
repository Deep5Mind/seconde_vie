-- =====================================================================
--  SECONDE VIE : gestion des droits d'accès (langage de contrôle, DCL)
-- ---------------------------------------------------------------------
--  Équipe   : Groupe 6 (groupe6), ISE 2, ENSAE Dakar, 2026-2027
--  Fichier  : sql/07_securite.sql
--  Exécution: en local, par un administrateur, base déjà créée :
--      mysql -u <administrateur> -p -e "SOURCE 07_securite.sql"
--  Ce script n'est PAS lancé par défaut : il modifie les comptes du
--  serveur. Les mots de passe sont masqués (***) et doivent être saisis
--  au moment de l'exécution, jamais enregistrés dans un fichier partagé.
-- ---------------------------------------------------------------------
--  Principe : chaque usage reçoit le minimum de droits (moindre
--  privilège). Les rôles regroupent les droits ; les comptes reçoivent
--  un rôle. Le visiteur ne voit que la vue du catalogue public (niveau
--  externe ANSI/SPARC) et jamais les tables.
-- =====================================================================

USE seconde_vie;

-- ---------------------------------------------------------------------
-- 1. Rôles
-- ---------------------------------------------------------------------
CREATE ROLE IF NOT EXISTS sv_lecteur;      -- visiteur, chercheur
CREATE ROLE IF NOT EXISTS sv_analyste;     -- statistiques, tableaux de bord
CREATE ROLE IF NOT EXISTS sv_application;  -- application web Flask
CREATE ROLE IF NOT EXISTS sv_admin;        -- administrateur de la base

-- Visiteur : lecture du seul catalogue des productions validées.
GRANT SELECT ON seconde_vie.v_catalogue_public TO sv_lecteur;

-- Analyste : lecture du catalogue et des tables utiles aux statistiques,
-- aucune écriture. Il ne voit ni les comptes, ni les messages, ni les PDF.
GRANT SELECT ON seconde_vie.v_catalogue_interne     TO sv_analyste;
GRANT SELECT ON seconde_vie.v_visibilite_production TO sv_analyste;
GRANT SELECT ON seconde_vie.production              TO sv_analyste;
GRANT SELECT ON seconde_vie.interaction             TO sv_analyste;
GRANT SELECT ON seconde_vie.citation                TO sv_analyste;
GRANT SELECT ON seconde_vie.etablissement           TO sv_analyste;
GRANT SELECT ON seconde_vie.pays                    TO sv_analyste;
GRANT SELECT ON seconde_vie.domaine_etude           TO sv_analyste;
GRANT SELECT ON seconde_vie.type_production         TO sv_analyste;
GRANT SELECT ON seconde_vie.couverture_geographique TO sv_analyste;

-- Application : lecture complète, écriture limitée à ce que les écrans
-- font réellement. Aucune suppression n'est accordée : une production
-- validée est archivée (RG-16) et un brouillon se supprime par
-- l'administrateur.
GRANT SELECT ON seconde_vie.* TO sv_application;
GRANT INSERT ON seconde_vie.production              TO sv_application;
GRANT INSERT ON seconde_vie.collaboration           TO sv_application;
GRANT INSERT ON seconde_vie.encadrement             TO sv_application;
GRANT INSERT ON seconde_vie.mot_cle                 TO sv_application;
GRANT INSERT ON seconde_vie.production_mot_cle      TO sv_application;
GRANT INSERT ON seconde_vie.couverture_geographique TO sv_application;
GRANT INSERT ON seconde_vie.version_production      TO sv_application;
GRANT INSERT ON seconde_vie.ressource               TO sv_application;
GRANT INSERT ON seconde_vie.interaction             TO sv_application;
GRANT INSERT ON seconde_vie.fichier_pdf             TO sv_application;
GRANT INSERT ON seconde_vie.etudiant                TO sv_application;
GRANT INSERT ON seconde_vie.compte                  TO sv_application;
GRANT INSERT ON seconde_vie.message                 TO sv_application;
GRANT INSERT ON seconde_vie.encadreur               TO sv_application;
GRANT INSERT ON seconde_vie.etablissement           TO sv_application;
GRANT INSERT ON seconde_vie.departement             TO sv_application;
GRANT INSERT ON seconde_vie.filiere                 TO sv_application;
-- Droits de mise à jour au niveau des colonnes : décision de validation,
-- notice modifiée par l'auteur, version courante, mot de passe et message lu.
GRANT UPDATE (statut_validation, date_validation, commentaire_validation, id_validateur,
              titre, resume, niveau_acces)
      ON seconde_vie.production TO sv_application;
GRANT UPDATE (est_courante) ON seconde_vie.version_production TO sv_application;
GRANT UPDATE (empreinte_mdp) ON seconde_vie.compte TO sv_application;
GRANT UPDATE (est_lu) ON seconde_vie.message TO sv_application;
-- Un travail à vérifier peut être confié à un autre encadreur.
GRANT UPDATE (id_encadreur) ON seconde_vie.encadrement TO sv_application;

-- Administrateur : tous les droits sur la seule base seconde_vie.
GRANT ALL PRIVILEGES ON seconde_vie.* TO sv_admin;

-- ---------------------------------------------------------------------
-- 2. Comptes (mots de passe masqués : remplacer *** à l'exécution)
-- ---------------------------------------------------------------------
CREATE USER IF NOT EXISTS 'sv_visiteur'@'localhost'  IDENTIFIED BY '***';
CREATE USER IF NOT EXISTS 'sv_analyste'@'localhost'  IDENTIFIED BY '***';
CREATE USER IF NOT EXISTS 'sv_app'@'localhost'       IDENTIFIED BY '***';
CREATE USER IF NOT EXISTS 'sv_dba'@'localhost'       IDENTIFIED BY '***';

GRANT sv_lecteur     TO 'sv_visiteur'@'localhost';
GRANT sv_analyste    TO 'sv_analyste'@'localhost';
GRANT sv_application TO 'sv_app'@'localhost';
GRANT sv_admin       TO 'sv_dba'@'localhost';

SET DEFAULT ROLE sv_lecteur     FOR 'sv_visiteur'@'localhost';
SET DEFAULT ROLE sv_analyste    FOR 'sv_analyste'@'localhost';
SET DEFAULT ROLE sv_application FOR 'sv_app'@'localhost';
SET DEFAULT ROLE sv_admin       FOR 'sv_dba'@'localhost';

-- ---------------------------------------------------------------------
-- 3. Contrôles et retrait de droits (exemples)
-- ---------------------------------------------------------------------
-- Vérifier les droits d'un compte :
--   SHOW GRANTS FOR 'sv_app'@'localhost';
--   SHOW GRANTS FOR sv_application;
-- Retirer un droit devenu inutile (REVOKE) :
--   REVOKE INSERT ON seconde_vie.ressource FROM sv_application;
-- Supprimer un compte :
--   DROP USER 'sv_visiteur'@'localhost';

-- Fin de 07_securite.sql
