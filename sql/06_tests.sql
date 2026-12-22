-- =====================================================================
--  SECONDE VIE : jeu de tests des contraintes d'intégrité
-- ---------------------------------------------------------------------
--  Équipe   : Groupe 6 (groupe6), ISE 2, ENSAE Dakar, 2026-2027
--  Fichier  : sql/06_tests.sql
--  Lancement (l'option --force fait continuer le script après chaque
--  erreur attendue) :
--      mysql -u <utilisateur> -p --force --table seconde_vie -e "SOURCE 06_tests.sql"
--  Chaque test T01 à T18 tente une opération interdite et DOIT échouer
--  avec le message indiqué. Les tests T19 et T20 vérifient au contraire
--  que des opérations autorisées passent, et T21 qu'une publication est refusée. Tout est annulé par le ROLLBACK final.
-- =====================================================================

SET NAMES utf8mb4;
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';
START TRANSACTION;

-- T01 Intégrité de clé (RG-09) : deux versions courantes pour une même
-- production. Attendu : ERROR 1062, doublon sur uq_version_courante.
SELECT 'T01 deux versions courantes' AS test;
INSERT INTO version_production (id_production, numero_version, chemin_pdf, note_modification, est_courante, id_deposant)
VALUES (1, 'v3.0', 'depots/test.pdf', 'Test', 1, 1);

-- T02 Intégrité de domaine (RG-08) : numéro de version mal formé.
-- Attendu : ERROR 4025, contrainte ck_version_numero.
SELECT 'T02 numero de version mal forme' AS test;
INSERT INTO version_production (id_production, numero_version, chemin_pdf, note_modification, est_courante, id_deposant)
VALUES (1, 'version 3', 'depots/test.pdf', 'Test', 0, 1);

-- T03 RG-08 : même numéro de version déposé deux fois.
-- Attendu : ERROR 1062, doublon sur uq_version_numero.
SELECT 'T03 numero de version deja utilise' AS test;
INSERT INTO version_production (id_production, numero_version, chemin_pdf, note_modification, est_courante, id_deposant)
VALUES (1, 'v1.1', 'depots/test.pdf', 'Test', 0, 1);

-- T04 RG-13 (déclencheur) : création directe d'une production validée.
-- Attendu : ERROR 1644, « RG-13 : une nouvelle production doit etre au statut brouillon, soumise ou publiee ».
SELECT 'T04 production creee deja validee' AS test;
INSERT INTO production (code_production, titre, resume, date_publication, statut_validation, id_type, id_domaine, id_etablissement)
VALUES ('SV-2026-0099', 'Test', 'Test', '2026-12-01', 'validee', 1, 2, 1);

-- T05 RG-14 (déclencheur) : validation par un encadreur qui n'encadre pas
-- la production (l'encadreur 1 n'encadre pas la production 13).
-- Attendu : ERROR 1644, « RG-14 : le validateur doit encadrer cette production ».
SELECT 'T05 validateur non encadrant' AS test;
UPDATE production SET statut_validation = 'validee', id_validateur = 1, date_validation = NOW()
 WHERE id_production = 13;

-- T06 RG-15 : décision « validee » sans validateur ni date.
-- Attendu : ERROR 1644 (RG-14), le déclencheur s'exécutant avant le CHECK ck_production_decision.
SELECT 'T06 validation sans validateur' AS test;
UPDATE production SET statut_validation = 'validee' WHERE id_production = 10;

-- T07 RG-16 (déclencheur) : suppression d'une production validée.
-- Attendu : ERROR 1644, « RG-16 : une production validee est archivee... ».
SELECT 'T07 suppression d''une production validee' AS test;
DELETE FROM production WHERE id_production = 1;

-- T08 RG-11 : deuxième auteur principal pour une même production.
-- Attendu : ERROR 1062, doublon sur uq_collaboration_principal.
SELECT 'T08 deux auteurs principaux' AS test;
INSERT INTO collaboration (id_production, id_etudiant, role_auteur, ordre_auteur)
VALUES (1, 2, 'auteur_principal', 2);

-- T09 Intégrité référentielle (ON DELETE RESTRICT) : suppression d'un
-- étudiant auteur d'une production. Attendu : ERROR 1451.
SELECT 'T09 suppression d''un auteur' AS test;
DELETE FROM etudiant WHERE id_etudiant = 1;

-- T10 RG-21 : partage sans canal. Attendu : ERROR 4025, ck_interaction_partage.
SELECT 'T10 partage sans canal' AS test;
INSERT INTO interaction (type_interaction, id_production) VALUES ('partage', 1);

-- T11 RG-20 : téléchargement d'une version appartenant à une autre
-- production (la version 1 appartient à la production 1, pas à la 2).
-- Attendu : ERROR 1452, clé étrangère composée fk_interaction_version.
SELECT 'T11 version d''une autre production' AS test;
INSERT INTO interaction (type_interaction, id_production, id_version) VALUES ('telechargement', 2, 1);

-- T12 RG-23 : une production qui se cite elle-même.
-- Attendu : ERROR 4025, ck_citation_autocitation.
SELECT 'T12 autocitation' AS test;
INSERT INTO citation (id_production_citee, id_production_citante, date_citation) VALUES (1, 1, CURDATE());

-- T13 Intégrité de domaine : adresse électronique invalide et code pays
-- en minuscules. Attendu : deux ERROR 4025 (ck_etudiant_email, ck_pays_code).
SELECT 'T13 email et code pays invalides' AS test;
INSERT INTO etudiant (nom, prenom, email, annee_entree, id_filiere, id_niveau)
VALUES ('TEST', 'Test', 'adresse-invalide', 2025, 1, 7);
INSERT INTO pays (code_iso, nom_pays, sous_region) VALUES ('sn', 'Pays test', 'Afrique de l''Ouest');

-- T14 RG-06 : encadreur sans établissement ni organisme de rattachement.
-- Attendu : ERROR 4025, ck_encadreur_rattachement.
SELECT 'T14 encadreur sans rattachement' AS test;
INSERT INTO encadreur (titre, nom, prenom, email, fonction)
VALUES ('Dr', 'TEST', 'Test', 'test@exemple.edu.test', 'Enseignant');

-- T15 RG-25 : compte sans titulaire (ni étudiant, ni encadreur).
-- Attendu : ERROR 4025, ck_compte_titulaire.
SELECT 'T15 compte sans titulaire' AS test;
INSERT INTO compte (est_admin) VALUES (0);

-- T16 RG-26 : niveau d'accès inconnu. Attendu : ERROR 4025, ck_production_acces.
SELECT 'T16 niveau d''acces inconnu' AS test;
UPDATE production SET niveau_acces = 'secret' WHERE id_production = 1;

-- T17 RG-27 : message sans expéditeur identifiable.
-- Attendu : ERROR 4025, ck_message_expediteur.
SELECT 'T17 message anonyme' AS test;
INSERT INTO message (contenu, id_production) VALUES ('Bonjour', 1);

-- T18 RG-29 (déclencheur) : titre modifié après validation.
-- Attendu : ERROR 1644, « RG-29 : le titre et le resume... ».
SELECT 'T18 titre modifie apres validation' AS test;
UPDATE production SET titre = 'Un autre titre' WHERE id_production = 1;

-- T19 Opération autorisée : un projet personnel, sans encadreur, est refusé
-- à l'encadreur 2 (Attendu : ERROR 1644, RG-14) puis validé par
-- l'administrateur, l'encadreur 1. Attendu : statut validee.
SELECT 'T19 projet personnel valide par l''administrateur' AS test;
UPDATE production SET statut_validation = 'validee', id_validateur = 2, date_validation = NOW() WHERE id_production = 14;
UPDATE production SET statut_validation = 'validee', id_validateur = 1, date_validation = NOW() WHERE id_production = 14;
SELECT id_production, statut_validation, id_validateur FROM production WHERE id_production = 14;
UPDATE production SET statut_validation = 'brouillon', id_validateur = NULL, date_validation = NULL WHERE id_production = 14;

-- T20 Opération autorisée : suppression d'un brouillon (production 14).
-- Les lignes dépendantes (mots-clés, pays, collaboration) partent en
-- cascade. Attendu : 1 ligne supprimée, puis effectifs à 0.
SELECT 'T20 suppression d''un brouillon (autorisee)' AS test;
DELETE FROM production WHERE id_production = 14;
SELECT (SELECT COUNT(*) FROM production WHERE id_production = 14)          AS production_restante,
       (SELECT COUNT(*) FROM production_mot_cle WHERE id_production = 14)  AS mots_cles_restants,
       (SELECT COUNT(*) FROM collaboration WHERE id_production = 14)       AS auteurs_restants;

-- T21 RG-30 (déclencheur) : mise en ligne sans vérification d'une production déjà
-- confiée à un encadreur. Attendu : ERROR 1644, « RG-30 : cette production est confiee... ».
SELECT 'T21 publication d''une production confiee a un encadreur' AS test;
UPDATE production SET statut_validation = 'publiee' WHERE id_production = 13;

ROLLBACK;
SELECT 'Fin des tests : la base est revenue a son etat initial' AS bilan;
