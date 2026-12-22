-- Seconde Vie (Groupe 6) : transforme un compte étudiant en compte administrateur
-- 1. Sur le site, créer un compte avec l'adresse réservée à l'administration.
-- 2. Remplacer l'adresse ci-dessous par celle de ce compte, puis exécuter tout le texte
--    dans l'onglet SQL de phpMyAdmin. Le mot de passe choisi sur le site reste le même.
-- Un compte qui a déjà déposé un travail est refusé : ses productions doivent garder leur auteur.

SET NAMES utf8mb4;
SET @adresse = CONVERT('adresse@a.remplacer' USING utf8mb4) COLLATE utf8mb4_unicode_ci;
SET @titre = 'Mme';          -- 'Pr', 'Dr', 'M.' ou 'Mme'

START TRANSACTION;

SET @id_etudiant = (SELECT e.id_etudiant
                      FROM etudiant e
                      JOIN compte c ON c.id_etudiant = e.id_etudiant
                     WHERE e.email = @adresse
                       AND NOT EXISTS (SELECT 1 FROM collaboration co WHERE co.id_etudiant = e.id_etudiant));

INSERT INTO encadreur (titre, nom, prenom, email, fonction, id_etablissement)
SELECT @titre, e.nom, e.prenom, e.email, 'Administration de Seconde Vie', d.id_etablissement
  FROM etudiant e
  JOIN filiere f     ON f.id_filiere = e.id_filiere
  JOIN departement d ON d.id_departement = f.id_departement
 WHERE e.id_etudiant = @id_etudiant;

UPDATE compte
   SET id_etudiant = NULL, est_admin = 1,
       id_encadreur = (SELECT id_encadreur FROM encadreur WHERE email = @adresse)
 WHERE id_etudiant = @id_etudiant;

DELETE FROM etudiant WHERE id_etudiant = @id_etudiant;

COMMIT;

-- Résultat attendu : une ligne, avec est_admin = 1. Aucune ligne : l'adresse n'a pas été trouvée.
SELECT c.id_compte, en.prenom, en.nom, c.est_admin
  FROM compte c JOIN encadreur en ON en.id_encadreur = c.id_encadreur
 WHERE en.email = @adresse;
