-- Seconde Vie (Groupe 6) : mise à jour d'une base déjà installée, sans perte de données
-- Ajoute la publication sans vérification (statut « publiee ») et tous les pays.
-- À importer une fois, base choisie dans phpMyAdmin. Une base neuve n'en a pas besoin :
-- les fichiers 01 à 04 contiennent déjà ces changements. Le relancer est sans effet.

SET NAMES utf8mb4;
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- 1. Nouveau statut : « publiee » = mise en ligne sans vérification
ALTER TABLE production DROP CONSTRAINT IF EXISTS ck_production_statut;
ALTER TABLE production ADD CONSTRAINT ck_production_statut CHECK (statut_validation IN
  ('brouillon', 'soumise', 'en_revision', 'publiee', 'validee', 'rejetee'));

-- 2. Règles de gestion : les 3 triggers sont recréés
DROP TRIGGER IF EXISTS trg_production_avant_insertion;
DROP TRIGGER IF EXISTS trg_production_avant_validation;
DROP TRIGGER IF EXISTS trg_production_avant_suppression;

DELIMITER $$

-- RG-13 : une production entre dans la base au statut « brouillon », « soumise »
-- (vérification demandée) ou « publiee » (mise en ligne sans vérification) ;
-- la validation ne peut intervenir qu'ensuite.
CREATE TRIGGER trg_production_avant_insertion
BEFORE INSERT ON production
FOR EACH ROW
BEGIN
  IF NEW.statut_validation NOT IN ('brouillon', 'soumise', 'publiee') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'RG-13 : une nouvelle production doit etre au statut brouillon, soumise ou publiee.';
  END IF;
END$$

-- RG-14 : seul un encadreur rattaché à la production (table encadrement)
-- peut prononcer sa validation ou son rejet. Pour un projet personnel, sans
-- aucun encadreur, c'est l'administrateur qui décide.
-- RG-29 : après validation, le titre et le résumé ne changent plus.
-- RG-30 : une production déjà confiée à un encadreur ne peut plus être mise en
-- ligne sans vérification ; elle attend sa décision.
CREATE TRIGGER trg_production_avant_validation
BEFORE UPDATE ON production
FOR EACH ROW
BEGIN
  IF NEW.statut_validation IN ('validee', 'rejetee')
     AND (OLD.statut_validation <> NEW.statut_validation
          OR NOT (OLD.id_validateur <=> NEW.id_validateur)) THEN
    IF EXISTS (SELECT 1 FROM encadrement e WHERE e.id_production = NEW.id_production) THEN
      IF NOT EXISTS (SELECT 1
                       FROM encadrement e
                      WHERE e.id_production = NEW.id_production
                        AND e.id_encadreur  = NEW.id_validateur) THEN
        SIGNAL SQLSTATE '45000'
          SET MESSAGE_TEXT = 'RG-14 : le validateur doit encadrer cette production.';
      END IF;
    ELSEIF NOT EXISTS (SELECT 1
                         FROM compte c
                        WHERE c.id_encadreur = NEW.id_validateur
                          AND c.est_admin = 1) THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'RG-14 : un projet sans encadreur est valide par un administrateur.';
    END IF;
  END IF;
  IF OLD.statut_validation = 'validee'
     AND (NEW.titre <> OLD.titre OR NEW.resume <> OLD.resume) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'RG-29 : le titre et le resume d une production validee ne changent plus.';
  END IF;
  IF NEW.statut_validation = 'publiee' AND OLD.statut_validation <> 'publiee'
     AND EXISTS (SELECT 1 FROM encadrement e WHERE e.id_production = NEW.id_production) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'RG-30 : cette production est confiee a un encadreur, elle attend sa decision.';
  END IF;
END$$

-- RG-16 : une production validée appartient au patrimoine archivé ;
-- elle ne peut pas être supprimée physiquement.
CREATE TRIGGER trg_production_avant_suppression
BEFORE DELETE ON production
FOR EACH ROW
BEGIN
  IF OLD.statut_validation = 'validee' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'RG-16 : une production validee est archivee et ne peut pas etre supprimee.';
  END IF;
END$$

DELIMITER ;

-- 3. Catalogues : les productions non vérifiées y figurent, avec leur statut
-- Catalogue des personnes connectées : productions vérifiées ou publiées
-- sans vérification, publiques ou internes, avec leur contexte complet. Les productions restreintes n'y sont pas.
CREATE OR REPLACE VIEW v_catalogue_interne AS
SELECT p.id_production,
       p.code_production,
       p.titre,
       p.resume,
       p.date_publication,
       YEAR(p.date_publication) AS annee_publication,
       p.langue,
       p.licence,
       p.niveau_acces,
       p.statut_validation,
       t.id_type,
       t.libelle_type,
       d.id_domaine,
       d.nom_domaine,
       e.id_etablissement,
       e.nom_etablissement,
       e.sigle               AS sigle_etablissement,
       pa.id_pays,
       pa.nom_pays,
       vc.numero_version     AS version_courante,
       vc.chemin_pdf,
       vis.nb_consultations,
       vis.nb_telechargements,
       vis.nb_partages,
       vis.nb_citations
  FROM production p
  JOIN type_production t          ON t.id_type = p.id_type
  JOIN domaine_etude d            ON d.id_domaine = p.id_domaine
  JOIN etablissement e            ON e.id_etablissement = p.id_etablissement
  JOIN pays pa                    ON pa.id_pays = e.id_pays
  LEFT JOIN v_version_courante vc ON vc.id_production = p.id_production
  JOIN v_visibilite_production vis ON vis.id_production = p.id_production
 WHERE p.statut_validation IN ('publiee', 'validee')
   AND p.niveau_acces <> 'restreint';

-- Catalogue public : ce que voit un visiteur sans compte.
CREATE OR REPLACE VIEW v_catalogue_public AS
SELECT c.*
  FROM v_catalogue_interne c
 WHERE c.niveau_acces = 'public';

-- 4. Tous les pays (ceux qui existent déjà sont gardés tels quels)
INSERT IGNORE INTO pays (code_iso, nom_pays, sous_region) VALUES
  ('CV', 'Cap-Vert', 'Afrique de l''Ouest'),
  ('GM', 'Gambie', 'Afrique de l''Ouest'),
  ('GN', 'Guinée', 'Afrique de l''Ouest'),
  ('GW', 'Guinée-Bissau', 'Afrique de l''Ouest'),
  ('LR', 'Liberia', 'Afrique de l''Ouest'),
  ('MR', 'Mauritanie', 'Afrique de l''Ouest'),
  ('SL', 'Sierra Leone', 'Afrique de l''Ouest'),
  ('AO', 'Angola', 'Afrique centrale'),
  ('CF', 'République centrafricaine', 'Afrique centrale'),
  ('CG', 'République du Congo', 'Afrique centrale'),
  ('GQ', 'Guinée équatoriale', 'Afrique centrale'),
  ('ST', 'Sao Tomé-et-Principe', 'Afrique centrale'),
  ('BI', 'Burundi', 'Afrique de l''Est'),
  ('KM', 'Comores', 'Afrique de l''Est'),
  ('DJ', 'Djibouti', 'Afrique de l''Est'),
  ('ER', 'Érythrée', 'Afrique de l''Est'),
  ('MW', 'Malawi', 'Afrique de l''Est'),
  ('MU', 'Maurice', 'Afrique de l''Est'),
  ('MZ', 'Mozambique', 'Afrique de l''Est'),
  ('UG', 'Ouganda', 'Afrique de l''Est'),
  ('SC', 'Seychelles', 'Afrique de l''Est'),
  ('SO', 'Somalie', 'Afrique de l''Est'),
  ('SS', 'Soudan du Sud', 'Afrique de l''Est'),
  ('TZ', 'Tanzanie', 'Afrique de l''Est'),
  ('ZM', 'Zambie', 'Afrique de l''Est'),
  ('ZW', 'Zimbabwe', 'Afrique de l''Est'),
  ('DZ', 'Algérie', 'Afrique du Nord'),
  ('EG', 'Égypte', 'Afrique du Nord'),
  ('LY', 'Libye', 'Afrique du Nord'),
  ('SD', 'Soudan', 'Afrique du Nord'),
  ('BW', 'Botswana', 'Afrique australe'),
  ('SZ', 'Eswatini', 'Afrique australe'),
  ('LS', 'Lesotho', 'Afrique australe'),
  ('NA', 'Namibie', 'Afrique australe'),
  ('AF', 'Afghanistan', 'Hors Afrique'),
  ('AL', 'Albanie', 'Hors Afrique'),
  ('DE', 'Allemagne', 'Hors Afrique'),
  ('AD', 'Andorre', 'Hors Afrique'),
  ('AG', 'Antigua-et-Barbuda', 'Hors Afrique'),
  ('SA', 'Arabie saoudite', 'Hors Afrique'),
  ('AR', 'Argentine', 'Hors Afrique'),
  ('AM', 'Arménie', 'Hors Afrique'),
  ('AU', 'Australie', 'Hors Afrique'),
  ('AT', 'Autriche', 'Hors Afrique'),
  ('AZ', 'Azerbaïdjan', 'Hors Afrique'),
  ('BS', 'Bahamas', 'Hors Afrique'),
  ('BH', 'Bahreïn', 'Hors Afrique'),
  ('BD', 'Bangladesh', 'Hors Afrique'),
  ('BB', 'Barbade', 'Hors Afrique'),
  ('BE', 'Belgique', 'Hors Afrique'),
  ('BZ', 'Belize', 'Hors Afrique'),
  ('BT', 'Bhoutan', 'Hors Afrique'),
  ('BY', 'Biélorussie', 'Hors Afrique'),
  ('MM', 'Birmanie', 'Hors Afrique'),
  ('BO', 'Bolivie', 'Hors Afrique'),
  ('BA', 'Bosnie-Herzégovine', 'Hors Afrique'),
  ('BR', 'Brésil', 'Hors Afrique'),
  ('BN', 'Brunei', 'Hors Afrique'),
  ('BG', 'Bulgarie', 'Hors Afrique'),
  ('KH', 'Cambodge', 'Hors Afrique'),
  ('CA', 'Canada', 'Hors Afrique'),
  ('CL', 'Chili', 'Hors Afrique'),
  ('CN', 'Chine', 'Hors Afrique'),
  ('CY', 'Chypre', 'Hors Afrique'),
  ('CO', 'Colombie', 'Hors Afrique'),
  ('KP', 'Corée du Nord', 'Hors Afrique'),
  ('KR', 'Corée du Sud', 'Hors Afrique'),
  ('CR', 'Costa Rica', 'Hors Afrique'),
  ('HR', 'Croatie', 'Hors Afrique'),
  ('CU', 'Cuba', 'Hors Afrique'),
  ('DK', 'Danemark', 'Hors Afrique'),
  ('DM', 'Dominique', 'Hors Afrique'),
  ('AE', 'Émirats arabes unis', 'Hors Afrique'),
  ('EC', 'Équateur', 'Hors Afrique'),
  ('ES', 'Espagne', 'Hors Afrique'),
  ('EE', 'Estonie', 'Hors Afrique'),
  ('US', 'États-Unis', 'Hors Afrique'),
  ('FJ', 'Fidji', 'Hors Afrique'),
  ('FI', 'Finlande', 'Hors Afrique'),
  ('FR', 'France', 'Hors Afrique'),
  ('GE', 'Géorgie', 'Hors Afrique'),
  ('GR', 'Grèce', 'Hors Afrique'),
  ('GD', 'Grenade', 'Hors Afrique'),
  ('GT', 'Guatemala', 'Hors Afrique'),
  ('GY', 'Guyana', 'Hors Afrique'),
  ('HT', 'Haïti', 'Hors Afrique'),
  ('HN', 'Honduras', 'Hors Afrique'),
  ('HU', 'Hongrie', 'Hors Afrique'),
  ('MH', 'Îles Marshall', 'Hors Afrique'),
  ('SB', 'Îles Salomon', 'Hors Afrique'),
  ('IN', 'Inde', 'Hors Afrique'),
  ('ID', 'Indonésie', 'Hors Afrique'),
  ('IQ', 'Irak', 'Hors Afrique'),
  ('IR', 'Iran', 'Hors Afrique'),
  ('IE', 'Irlande', 'Hors Afrique'),
  ('IS', 'Islande', 'Hors Afrique'),
  ('IL', 'Israël', 'Hors Afrique'),
  ('IT', 'Italie', 'Hors Afrique'),
  ('JM', 'Jamaïque', 'Hors Afrique'),
  ('JP', 'Japon', 'Hors Afrique'),
  ('JO', 'Jordanie', 'Hors Afrique'),
  ('KZ', 'Kazakhstan', 'Hors Afrique'),
  ('KG', 'Kirghizistan', 'Hors Afrique'),
  ('KI', 'Kiribati', 'Hors Afrique'),
  ('KW', 'Koweït', 'Hors Afrique'),
  ('LA', 'Laos', 'Hors Afrique'),
  ('LV', 'Lettonie', 'Hors Afrique'),
  ('LB', 'Liban', 'Hors Afrique'),
  ('LI', 'Liechtenstein', 'Hors Afrique'),
  ('LT', 'Lituanie', 'Hors Afrique'),
  ('LU', 'Luxembourg', 'Hors Afrique'),
  ('MK', 'Macédoine du Nord', 'Hors Afrique'),
  ('MY', 'Malaisie', 'Hors Afrique'),
  ('MV', 'Maldives', 'Hors Afrique'),
  ('MT', 'Malte', 'Hors Afrique'),
  ('MX', 'Mexique', 'Hors Afrique'),
  ('FM', 'Micronésie', 'Hors Afrique'),
  ('MD', 'Moldavie', 'Hors Afrique'),
  ('MC', 'Monaco', 'Hors Afrique'),
  ('MN', 'Mongolie', 'Hors Afrique'),
  ('ME', 'Monténégro', 'Hors Afrique'),
  ('NR', 'Nauru', 'Hors Afrique'),
  ('NP', 'Népal', 'Hors Afrique'),
  ('NI', 'Nicaragua', 'Hors Afrique'),
  ('NO', 'Norvège', 'Hors Afrique'),
  ('NZ', 'Nouvelle-Zélande', 'Hors Afrique'),
  ('OM', 'Oman', 'Hors Afrique'),
  ('UZ', 'Ouzbékistan', 'Hors Afrique'),
  ('PK', 'Pakistan', 'Hors Afrique'),
  ('PW', 'Palaos', 'Hors Afrique'),
  ('PS', 'Palestine', 'Hors Afrique'),
  ('PA', 'Panama', 'Hors Afrique'),
  ('PG', 'Papouasie-Nouvelle-Guinée', 'Hors Afrique'),
  ('PY', 'Paraguay', 'Hors Afrique'),
  ('NL', 'Pays-Bas', 'Hors Afrique'),
  ('PE', 'Pérou', 'Hors Afrique'),
  ('PH', 'Philippines', 'Hors Afrique'),
  ('PL', 'Pologne', 'Hors Afrique'),
  ('PT', 'Portugal', 'Hors Afrique'),
  ('QA', 'Qatar', 'Hors Afrique'),
  ('DO', 'République dominicaine', 'Hors Afrique'),
  ('CZ', 'République tchèque', 'Hors Afrique'),
  ('RO', 'Roumanie', 'Hors Afrique'),
  ('GB', 'Royaume-Uni', 'Hors Afrique'),
  ('RU', 'Russie', 'Hors Afrique'),
  ('KN', 'Saint-Christophe-et-Niévès', 'Hors Afrique'),
  ('LC', 'Sainte-Lucie', 'Hors Afrique'),
  ('SM', 'Saint-Marin', 'Hors Afrique'),
  ('VC', 'Saint-Vincent-et-les-Grenadines', 'Hors Afrique'),
  ('SV', 'Salvador', 'Hors Afrique'),
  ('WS', 'Samoa', 'Hors Afrique'),
  ('RS', 'Serbie', 'Hors Afrique'),
  ('SG', 'Singapour', 'Hors Afrique'),
  ('SK', 'Slovaquie', 'Hors Afrique'),
  ('SI', 'Slovénie', 'Hors Afrique'),
  ('LK', 'Sri Lanka', 'Hors Afrique'),
  ('SE', 'Suède', 'Hors Afrique'),
  ('CH', 'Suisse', 'Hors Afrique'),
  ('SR', 'Suriname', 'Hors Afrique'),
  ('SY', 'Syrie', 'Hors Afrique'),
  ('TJ', 'Tadjikistan', 'Hors Afrique'),
  ('TH', 'Thaïlande', 'Hors Afrique'),
  ('TL', 'Timor oriental', 'Hors Afrique'),
  ('TO', 'Tonga', 'Hors Afrique'),
  ('TT', 'Trinité-et-Tobago', 'Hors Afrique'),
  ('TM', 'Turkménistan', 'Hors Afrique'),
  ('TR', 'Turquie', 'Hors Afrique'),
  ('TV', 'Tuvalu', 'Hors Afrique'),
  ('UA', 'Ukraine', 'Hors Afrique'),
  ('UY', 'Uruguay', 'Hors Afrique'),
  ('VU', 'Vanuatu', 'Hors Afrique'),
  ('VA', 'Vatican', 'Hors Afrique'),
  ('VE', 'Venezuela', 'Hors Afrique'),
  ('VN', 'Viêt Nam', 'Hors Afrique'),
  ('YE', 'Yémen', 'Hors Afrique');

-- Résultat attendu : 3 triggers, 195 pays et autant de productions qu'avant
SELECT (SELECT COUNT(*) FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA = DATABASE()) AS nb_triggers,
       (SELECT COUNT(*) FROM pays) AS nb_pays,
       (SELECT COUNT(*) FROM production) AS nb_productions;
