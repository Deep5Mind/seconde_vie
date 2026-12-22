-- Seconde Vie (Groupe 6) : création des 26 tables

SET NAMES utf8mb4;
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';


-- ============================================================
-- PARTIE 1 : ACTEURS
-- ============================================================

CREATE TABLE pays (
  id_pays        SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code_iso       CHAR(2) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  nom_pays       VARCHAR(80)  NOT NULL,
  sous_region    VARCHAR(20)  NOT NULL,
  CONSTRAINT pk_pays PRIMARY KEY (id_pays),
  CONSTRAINT uq_pays_code UNIQUE (code_iso),
  CONSTRAINT uq_pays_nom UNIQUE (nom_pays),
  CONSTRAINT ck_pays_code CHECK (code_iso REGEXP '^[A-Z]{2}$'),
  CONSTRAINT ck_pays_sous_region CHECK (sous_region IN
    ('Afrique de l''Ouest', 'Afrique centrale', 'Afrique de l''Est',
     'Afrique du Nord', 'Afrique australe', 'Hors Afrique'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Pays, codifiés selon la norme ISO 3166-1 alpha-2';

CREATE TABLE etablissement (
  id_etablissement    SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  nom_etablissement   VARCHAR(150) NOT NULL,
  sigle               VARCHAR(20)  NULL,
  type_etablissement  VARCHAR(20)  NOT NULL,
  ville               VARCHAR(80)  NOT NULL,
  site_web            VARCHAR(255) NULL,
  id_pays             SMALLINT UNSIGNED NOT NULL,
  CONSTRAINT pk_etablissement PRIMARY KEY (id_etablissement),
  CONSTRAINT uq_etablissement_nom_pays UNIQUE (nom_etablissement, id_pays),
  CONSTRAINT ck_etablissement_type CHECK (type_etablissement IN
    ('universite', 'ecole', 'institut', 'centre_recherche')),
  CONSTRAINT ck_etablissement_site CHECK (site_web IS NULL OR site_web LIKE 'http%://%'),
  CONSTRAINT fk_etablissement_pays FOREIGN KEY (id_pays)
    REFERENCES pays (id_pays) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Universités, écoles, instituts de formation et centres de recherche';

CREATE TABLE departement (
  id_departement    SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  nom_departement   VARCHAR(150) NOT NULL,
  id_etablissement  SMALLINT UNSIGNED NOT NULL,
  CONSTRAINT pk_departement PRIMARY KEY (id_departement),
  CONSTRAINT uq_departement_nom UNIQUE (id_etablissement, nom_departement),
  CONSTRAINT fk_departement_etablissement FOREIGN KEY (id_etablissement)
    REFERENCES etablissement (id_etablissement) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Départements (ou facultés) internes à un établissement';

CREATE TABLE filiere (
  id_filiere      SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  nom_filiere     VARCHAR(150) NOT NULL,
  sigle_filiere   VARCHAR(20)  NULL,
  diplome_vise    VARCHAR(12)  NOT NULL,
  id_departement  SMALLINT UNSIGNED NOT NULL,
  CONSTRAINT pk_filiere PRIMARY KEY (id_filiere),
  CONSTRAINT uq_filiere_nom UNIQUE (id_departement, nom_filiere),
  CONSTRAINT ck_filiere_diplome CHECK (diplome_vise IN
    ('licence', 'master', 'ingenieur', 'doctorat', 'autre')),
  CONSTRAINT fk_filiere_departement FOREIGN KEY (id_departement)
    REFERENCES departement (id_departement) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Formations (filières) proposées par un département';

CREATE TABLE niveau_etude (
  id_niveau       TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code_niveau     VARCHAR(6)  CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  libelle_niveau  VARCHAR(60) NOT NULL,
  ordre_niveau    TINYINT UNSIGNED NOT NULL,
  CONSTRAINT pk_niveau_etude PRIMARY KEY (id_niveau),
  CONSTRAINT uq_niveau_code UNIQUE (code_niveau),
  CONSTRAINT uq_niveau_libelle UNIQUE (libelle_niveau),
  CONSTRAINT ck_niveau_ordre CHECK (ordre_niveau BETWEEN 1 AND 10)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Niveaux d''études (L1 à doctorat, cycle ingénieur)';

CREATE TABLE etudiant (
  id_etudiant       INT UNSIGNED NOT NULL AUTO_INCREMENT,
  nom               VARCHAR(80)  NOT NULL,
  prenom            VARCHAR(80)  NOT NULL,
  email             VARCHAR(150) NOT NULL,
  annee_entree      SMALLINT UNSIGNED NOT NULL,
  biographie        VARCHAR(600) NULL,
  date_inscription  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  id_filiere        SMALLINT UNSIGNED NOT NULL,
  id_niveau         TINYINT UNSIGNED NOT NULL,
  CONSTRAINT pk_etudiant PRIMARY KEY (id_etudiant),
  CONSTRAINT uq_etudiant_email UNIQUE (email),
  CONSTRAINT ck_etudiant_email CHECK (email LIKE '%_@_%._%'),
  CONSTRAINT ck_etudiant_annee CHECK (annee_entree BETWEEN 1990 AND 2100),
  CONSTRAINT fk_etudiant_filiere FOREIGN KEY (id_filiere)
    REFERENCES filiere (id_filiere) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_etudiant_niveau FOREIGN KEY (id_niveau)
    REFERENCES niveau_etude (id_niveau) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Étudiants déposants ; l''établissement se déduit de la filière (3FN)';

CREATE TABLE competence (
  id_competence   SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  nom_competence  VARCHAR(80) NOT NULL,
  categorie       VARCHAR(12) NOT NULL,
  CONSTRAINT pk_competence PRIMARY KEY (id_competence),
  CONSTRAINT uq_competence_nom UNIQUE (nom_competence),
  CONSTRAINT ck_competence_categorie CHECK (categorie IN
    ('langage', 'logiciel', 'methode', 'thematique', 'langue'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Référentiel des compétences (R, Stata, économétrie, anglais...)';

CREATE TABLE etudiant_competence (
  id_etudiant      INT UNSIGNED NOT NULL,
  id_competence    SMALLINT UNSIGNED NOT NULL,
  niveau_maitrise  VARCHAR(14) NOT NULL DEFAULT 'intermediaire',
  CONSTRAINT pk_etudiant_competence PRIMARY KEY (id_etudiant, id_competence),
  CONSTRAINT ck_etudiant_competence_niveau CHECK (niveau_maitrise IN
    ('debutant', 'intermediaire', 'avance', 'expert')),
  CONSTRAINT fk_etucomp_etudiant FOREIGN KEY (id_etudiant)
    REFERENCES etudiant (id_etudiant) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_etucomp_competence FOREIGN KEY (id_competence)
    REFERENCES competence (id_competence) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Association POSSEDER : compétences déclarées par un étudiant';

CREATE TABLE lien_portfolio (
  id_lien      INT UNSIGNED NOT NULL AUTO_INCREMENT,
  type_lien    VARCHAR(15)  NOT NULL,
  url          VARCHAR(500) NOT NULL,
  id_etudiant  INT UNSIGNED NOT NULL,
  CONSTRAINT pk_lien_portfolio PRIMARY KEY (id_lien),
  CONSTRAINT uq_lien_url UNIQUE (id_etudiant, url),
  CONSTRAINT ck_lien_type CHECK (type_lien IN
    ('github', 'gitlab', 'linkedin', 'google_scholar', 'orcid', 'kaggle',
     'site_personnel', 'autre')),
  CONSTRAINT ck_lien_url CHECK (url LIKE 'https://%'),
  CONSTRAINT fk_lien_etudiant FOREIGN KEY (id_etudiant)
    REFERENCES etudiant (id_etudiant) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Liens publics du portfolio d''un étudiant (GitHub, LinkedIn, ORCID...)';

CREATE TABLE encadreur (
  id_encadreur       INT UNSIGNED NOT NULL AUTO_INCREMENT,
  titre              VARCHAR(4)   NOT NULL,
  nom                VARCHAR(80)  NOT NULL,
  prenom             VARCHAR(80)  NOT NULL,
  email              VARCHAR(150) NOT NULL,
  fonction           VARCHAR(100) NOT NULL,
  organisme_externe  VARCHAR(150) NULL,
  id_etablissement   SMALLINT UNSIGNED NULL,
  CONSTRAINT pk_encadreur PRIMARY KEY (id_encadreur),
  CONSTRAINT uq_encadreur_email UNIQUE (email),
  CONSTRAINT ck_encadreur_titre CHECK (titre IN ('Pr', 'Dr', 'M.', 'Mme')),
  CONSTRAINT ck_encadreur_email CHECK (email LIKE '%_@_%._%'),
  CONSTRAINT ck_encadreur_rattachement CHECK
    (id_etablissement IS NOT NULL OR organisme_externe IS NOT NULL),
  CONSTRAINT fk_encadreur_etablissement FOREIGN KEY (id_etablissement)
    REFERENCES etablissement (id_etablissement) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Enseignants, chercheurs et maîtres de stage qui encadrent et valident';

CREATE TABLE compte (
  id_compte      INT UNSIGNED NOT NULL AUTO_INCREMENT,
  -- Empreinte (hachage) du mot de passe, jamais le mot de passe lui-même.
  -- NULL tant que le compte n'est pas activé.
  empreinte_mdp  VARCHAR(255) CHARACTER SET ascii COLLATE ascii_bin NULL,
  est_admin      TINYINT(1) NOT NULL DEFAULT 0,
  date_creation  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  id_etudiant    INT UNSIGNED NULL,
  id_encadreur   INT UNSIGNED NULL,
  CONSTRAINT pk_compte PRIMARY KEY (id_compte),
  CONSTRAINT uq_compte_etudiant UNIQUE (id_etudiant),
  CONSTRAINT uq_compte_encadreur UNIQUE (id_encadreur),
  -- Un compte appartient à un étudiant ou à un encadreur, jamais aux deux.
  CONSTRAINT ck_compte_titulaire CHECK ((id_etudiant IS NULL) <> (id_encadreur IS NULL)),
  -- Seul un encadreur peut être administrateur.
  CONSTRAINT ck_compte_admin CHECK (est_admin = 0 OR (est_admin = 1 AND id_encadreur IS NOT NULL)),
  CONSTRAINT fk_compte_etudiant FOREIGN KEY (id_etudiant)
    REFERENCES etudiant (id_etudiant) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_compte_encadreur FOREIGN KEY (id_encadreur)
    REFERENCES encadreur (id_encadreur) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Comptes de connexion ; l''adresse de connexion est l''email du titulaire';

-- La clé étrangère vers production est ajoutée en partie 2, une fois cette table créée
-- (de même pour encadrement).
CREATE TABLE collaboration (
  id_production   INT UNSIGNED NOT NULL,
  id_etudiant     INT UNSIGNED NOT NULL,
  role_auteur     VARCHAR(16) NOT NULL,
  ordre_auteur    TINYINT UNSIGNED NOT NULL,
  -- Colonne technique : 1 pour l'auteur principal, NULL sinon ; garantit
  -- qu'une production n'a jamais deux auteurs principaux.
  cle_principal   TINYINT(1) AS (IF(role_auteur = 'auteur_principal', 1, NULL)) PERSISTENT,
  CONSTRAINT pk_collaboration PRIMARY KEY (id_production, id_etudiant),
  CONSTRAINT uq_collaboration_ordre UNIQUE (id_production, ordre_auteur),
  CONSTRAINT uq_collaboration_principal UNIQUE (id_production, cle_principal),
  CONSTRAINT ck_collaboration_role CHECK (role_auteur IN
    ('auteur_principal', 'coauteur', 'membre_equipe')),
  CONSTRAINT ck_collaboration_ordre CHECK (ordre_auteur BETWEEN 1 AND 50),
  CONSTRAINT fk_collab_etudiant FOREIGN KEY (id_etudiant)
    REFERENCES etudiant (id_etudiant) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Association CONTRIBUER : étudiants auteurs, coauteurs ou membres d''équipe';

CREATE TABLE encadrement (
  id_production   INT UNSIGNED NOT NULL,
  id_encadreur    INT UNSIGNED NOT NULL,
  role_encadrant  VARCHAR(14) NOT NULL,
  CONSTRAINT pk_encadrement PRIMARY KEY (id_production, id_encadreur),
  CONSTRAINT ck_encadrement_role CHECK (role_encadrant IN
    ('directeur', 'co_encadrant', 'maitre_stage', 'rapporteur')),
  CONSTRAINT fk_encadrement_encadreur FOREIGN KEY (id_encadreur)
    REFERENCES encadreur (id_encadreur) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Association ENCADRER : directeur, co-encadrant, maître de stage, rapporteur';


-- ============================================================
-- PARTIE 2 : PRODUCTIONS
-- ============================================================

CREATE TABLE type_production (
  id_type        TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code_type      VARCHAR(20) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  libelle_type   VARCHAR(60) NOT NULL,
  description    VARCHAR(255) NULL,
  CONSTRAINT pk_type_production PRIMARY KEY (id_type),
  CONSTRAINT uq_type_code UNIQUE (code_type),
  CONSTRAINT uq_type_libelle UNIQUE (libelle_type)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Types de production : mémoire, analyse statistique, application, jeu de données...';

CREATE TABLE domaine_etude (
  id_domaine         SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  nom_domaine        VARCHAR(100) NOT NULL,
  id_domaine_parent  SMALLINT UNSIGNED NULL,
  CONSTRAINT pk_domaine_etude PRIMARY KEY (id_domaine),
  CONSTRAINT uq_domaine_nom UNIQUE (nom_domaine),
  CONSTRAINT fk_domaine_parent FOREIGN KEY (id_domaine_parent)
    REFERENCES domaine_etude (id_domaine) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Domaines d''étude hiérarchisés (association réflexive SOUS_DOMAINE_DE)';

CREATE TABLE projet_collectif (
  id_projet     SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  nom_projet    VARCHAR(150)  NOT NULL,
  description   VARCHAR(1000) NOT NULL,
  date_debut    DATE NOT NULL,
  date_fin      DATE NULL,
  CONSTRAINT pk_projet_collectif PRIMARY KEY (id_projet),
  CONSTRAINT uq_projet_nom UNIQUE (nom_projet),
  CONSTRAINT ck_projet_dates CHECK (date_fin IS NULL OR date_fin >= date_debut)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Projets collectifs (club, hackathon, projet tutoré) regroupant plusieurs productions';

CREATE TABLE production (
  id_production           INT UNSIGNED NOT NULL AUTO_INCREMENT,
  code_production         CHAR(12) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  titre                   VARCHAR(255) NOT NULL,
  resume                  TEXT NOT NULL,
  date_publication        DATE NOT NULL,
  langue                  CHAR(2) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'fr',
  licence                 VARCHAR(25) NOT NULL DEFAULT 'CC-BY-4.0',
  niveau_acces            VARCHAR(10) NOT NULL DEFAULT 'public',
  statut_validation       VARCHAR(12) NOT NULL DEFAULT 'soumise',
  date_validation         DATETIME NULL,
  commentaire_validation  VARCHAR(500) NULL,
  date_creation           DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  id_type                 TINYINT UNSIGNED NOT NULL,
  id_domaine              SMALLINT UNSIGNED NOT NULL,
  id_etablissement        SMALLINT UNSIGNED NOT NULL,
  id_projet               SMALLINT UNSIGNED NULL,
  id_validateur           INT UNSIGNED NULL,
  CONSTRAINT pk_production PRIMARY KEY (id_production),
  CONSTRAINT uq_production_code UNIQUE (code_production),
  CONSTRAINT ck_production_code CHECK (code_production REGEXP '^SV-[0-9]{4}-[0-9]{4}$'),
  CONSTRAINT ck_production_langue CHECK (langue IN ('fr', 'en', 'pt', 'ar', 'es', 'sw')),
  CONSTRAINT ck_production_licence CHECK (licence IN
    ('CC-BY-4.0', 'CC-BY-SA-4.0', 'CC-BY-NC-4.0', 'CC0-1.0', 'MIT', 'GPL-3.0',
     'tous_droits_reserves')),
  CONSTRAINT ck_production_acces CHECK (niveau_acces IN ('public', 'interne', 'restreint')),
  CONSTRAINT ck_production_statut CHECK (statut_validation IN
    -- « publiee » : mise en ligne par l'auteur sans vérification ; « validee » : vérifiée par un encadreur.
    ('brouillon', 'soumise', 'en_revision', 'publiee', 'validee', 'rejetee')),
  -- Une décision (validée ou rejetée) porte toujours un validateur et une date.
  CONSTRAINT ck_production_decision CHECK
    (statut_validation NOT IN ('validee', 'rejetee')
     OR (id_validateur IS NOT NULL AND date_validation IS NOT NULL)),
  CONSTRAINT fk_production_type FOREIGN KEY (id_type)
    REFERENCES type_production (id_type) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_production_domaine FOREIGN KEY (id_domaine)
    REFERENCES domaine_etude (id_domaine) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_production_etablissement FOREIGN KEY (id_etablissement)
    REFERENCES etablissement (id_etablissement) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_production_projet FOREIGN KEY (id_projet)
    REFERENCES projet_collectif (id_projet) ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT fk_production_validateur FOREIGN KEY (id_validateur)
    REFERENCES encadreur (id_encadreur) ON DELETE RESTRICT ON UPDATE CASCADE,
  INDEX idx_production_statut_date (statut_validation, date_publication),
  FULLTEXT INDEX ft_production_texte (titre, resume)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Productions académiques et techniques (notice descriptive)';

CREATE TABLE mot_cle (
  id_mot_cle  INT UNSIGNED NOT NULL AUTO_INCREMENT,
  libelle     VARCHAR(80) NOT NULL,
  CONSTRAINT pk_mot_cle PRIMARY KEY (id_mot_cle),
  CONSTRAINT uq_mot_cle_libelle UNIQUE (libelle)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Vocabulaire des mots-clés (un mot-clé n''est stocké qu''une fois)';

CREATE TABLE production_mot_cle (
  id_production  INT UNSIGNED NOT NULL,
  id_mot_cle     INT UNSIGNED NOT NULL,
  CONSTRAINT pk_production_mot_cle PRIMARY KEY (id_production, id_mot_cle),
  CONSTRAINT fk_prodmc_production FOREIGN KEY (id_production)
    REFERENCES production (id_production) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_prodmc_mot_cle FOREIGN KEY (id_mot_cle)
    REFERENCES mot_cle (id_mot_cle) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Association INDEXER : mots-clés d''une production';

CREATE TABLE couverture_geographique (
  id_production  INT UNSIGNED NOT NULL,
  id_pays        SMALLINT UNSIGNED NOT NULL,
  CONSTRAINT pk_couverture_geographique PRIMARY KEY (id_production, id_pays),
  CONSTRAINT fk_couv_production FOREIGN KEY (id_production)
    REFERENCES production (id_production) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_couv_pays FOREIGN KEY (id_pays)
    REFERENCES pays (id_pays) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Association PORTER_SUR : pays étudiés par une production';

-- Les tables collaboration et encadrement (partie 1) peuvent maintenant être reliées à production.
ALTER TABLE collaboration ADD CONSTRAINT fk_collab_production FOREIGN KEY (id_production)
  REFERENCES production (id_production) ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE encadrement ADD CONSTRAINT fk_encadrement_production FOREIGN KEY (id_production)
  REFERENCES production (id_production) ON DELETE CASCADE ON UPDATE CASCADE;


-- ============================================================
-- PARTIE 3 : RESSOURCES ET VISIBILITÉ
-- ============================================================

CREATE TABLE version_production (
  id_version         INT UNSIGNED NOT NULL AUTO_INCREMENT,
  numero_version     VARCHAR(10) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  chemin_pdf         VARCHAR(500) NOT NULL,
  taille_ko          INT UNSIGNED NULL,
  note_modification  VARCHAR(1000) NOT NULL,
  date_depot         DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  est_courante       TINYINT(1) NOT NULL DEFAULT 0,
  id_production      INT UNSIGNED NOT NULL,
  id_deposant        INT UNSIGNED NOT NULL,
  -- Colonne technique (niveau physique, absente du MLD) : vaut 1 pour
  -- la version courante et NULL sinon. L'index unique ci-dessous
  -- interdit ainsi deux versions courantes pour une même production,
  -- puisque plusieurs NULL sont admis dans un index UNIQUE.
  cle_courante       TINYINT(1) AS (IF(est_courante = 1, 1, NULL)) PERSISTENT,
  CONSTRAINT pk_version_production PRIMARY KEY (id_version),
  CONSTRAINT uq_version_numero UNIQUE (id_production, numero_version),
  CONSTRAINT uq_version_courante UNIQUE (id_production, cle_courante),
  CONSTRAINT uq_version_production UNIQUE (id_version, id_production),
  CONSTRAINT ck_version_numero CHECK (numero_version REGEXP '^v[0-9]+\\.[0-9]+$'),
  CONSTRAINT ck_version_courante CHECK (est_courante IN (0, 1)),
  CONSTRAINT fk_version_production FOREIGN KEY (id_production)
    REFERENCES production (id_production) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_version_deposant FOREIGN KEY (id_deposant)
    REFERENCES etudiant (id_etudiant) ON DELETE RESTRICT ON UPDATE CASCADE,
  INDEX idx_version_date (id_production, date_depot)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Historique des versions du document PDF ; aucune version n''est écrasée';

CREATE TABLE fichier_pdf (
  id_version      INT UNSIGNED NOT NULL,
  numero_morceau  SMALLINT UNSIGNED NOT NULL,
  contenu         MEDIUMBLOB NOT NULL,
  CONSTRAINT pk_fichier_pdf PRIMARY KEY (id_version, numero_morceau),
  CONSTRAINT ck_fichier_morceau CHECK (numero_morceau >= 1),
  CONSTRAINT fk_fichier_version FOREIGN KEY (id_version)
    REFERENCES version_production (id_version) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Contenu des PDF, découpé en morceaux de 400 Ko pour passer partout';

CREATE TABLE ressource (
  id_ressource    INT UNSIGNED NOT NULL AUTO_INCREMENT,
  type_ressource  VARCHAR(14)  NOT NULL,
  libelle         VARCHAR(150) NOT NULL,
  url             VARCHAR(500) NOT NULL,
  format          VARCHAR(30)  NULL,
  licence         VARCHAR(25)  NULL,
  date_ajout      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  id_production   INT UNSIGNED NOT NULL,
  CONSTRAINT pk_ressource PRIMARY KEY (id_ressource),
  CONSTRAINT uq_ressource_url UNIQUE (id_production, url),
  CONSTRAINT ck_ressource_type CHECK (type_ressource IN
    ('depot_code', 'application', 'jeu_donnees', 'presentation', 'video', 'autre')),
  CONSTRAINT ck_ressource_url CHECK (url LIKE 'http%://%'),
  CONSTRAINT fk_ressource_production FOREIGN KEY (id_production)
    REFERENCES production (id_production) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Ressources associées : dépôt de code, application en ligne, jeu de données...';

CREATE TABLE interaction (
  id_interaction      BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  type_interaction    VARCHAR(14) NOT NULL,
  canal_partage       VARCHAR(10) NULL,
  code_pays_visiteur  CHAR(2) CHARACTER SET ascii COLLATE ascii_bin NULL,
  date_interaction    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  id_production       INT UNSIGNED NOT NULL,
  id_version          INT UNSIGNED NULL,
  id_compte           INT UNSIGNED NULL,
  CONSTRAINT pk_interaction PRIMARY KEY (id_interaction),
  CONSTRAINT ck_interaction_type CHECK (type_interaction IN
    ('consultation', 'telechargement', 'partage')),
  CONSTRAINT ck_interaction_canal CHECK (canal_partage IS NULL OR canal_partage IN
    ('whatsapp', 'linkedin', 'email', 'x', 'facebook', 'lien')),
  -- Un partage précise toujours son canal ; les autres interactions jamais.
  CONSTRAINT ck_interaction_partage CHECK
    ((type_interaction = 'partage' AND canal_partage IS NOT NULL)
     OR (type_interaction <> 'partage' AND canal_partage IS NULL)),
  -- Un téléchargement porte toujours sur une version précise.
  CONSTRAINT ck_interaction_telechargement CHECK
    (type_interaction <> 'telechargement' OR id_version IS NOT NULL),
  CONSTRAINT ck_interaction_pays CHECK
    (code_pays_visiteur IS NULL OR code_pays_visiteur REGEXP '^[A-Z]{2}$'),
  CONSTRAINT fk_interaction_production FOREIGN KEY (id_production)
    REFERENCES production (id_production) ON DELETE CASCADE ON UPDATE CASCADE,
  -- Clé étrangère composée : la version téléchargée appartient
  -- obligatoirement à la production concernée.
  CONSTRAINT fk_interaction_version FOREIGN KEY (id_version, id_production)
    REFERENCES version_production (id_version, id_production) ON DELETE CASCADE ON UPDATE CASCADE,
  -- NULL pour un visiteur non connecté.
  CONSTRAINT fk_interaction_compte FOREIGN KEY (id_compte)
    REFERENCES compte (id_compte) ON DELETE SET NULL ON UPDATE CASCADE,
  INDEX idx_interaction_production_type (id_production, type_interaction),
  INDEX idx_interaction_date (date_interaction)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Journal des consultations, téléchargements et partages (les compteurs en sont déduits)';

CREATE TABLE citation (
  id_citation            INT UNSIGNED NOT NULL AUTO_INCREMENT,
  reference_externe      VARCHAR(500) NULL,
  date_citation          DATE NOT NULL,
  id_production_citee    INT UNSIGNED NOT NULL,
  id_production_citante  INT UNSIGNED NULL,
  CONSTRAINT pk_citation PRIMARY KEY (id_citation),
  CONSTRAINT uq_citation_couple UNIQUE (id_production_citee, id_production_citante),
  CONSTRAINT ck_citation_source CHECK
    (id_production_citante IS NOT NULL OR reference_externe IS NOT NULL),
  CONSTRAINT ck_citation_autocitation CHECK
    (id_production_citante IS NULL OR id_production_citante <> id_production_citee),
  CONSTRAINT fk_citation_citee FOREIGN KEY (id_production_citee)
    REFERENCES production (id_production) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_citation_citante FOREIGN KEY (id_production_citante)
    REFERENCES production (id_production) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Entité CITATION (associations CITER et ETRE_CITEE) : citation par une production de la base ou par une référence externe';

CREATE TABLE message (
  id_message        INT UNSIGNED NOT NULL AUTO_INCREMENT,
  contenu           VARCHAR(2000) NOT NULL,
  nom_expediteur    VARCHAR(120) NULL,
  email_expediteur  VARCHAR(150) NULL,
  date_envoi        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  est_lu            TINYINT(1) NOT NULL DEFAULT 0,
  id_production     INT UNSIGNED NOT NULL,
  id_compte         INT UNSIGNED NULL,
  CONSTRAINT pk_message PRIMARY KEY (id_message),
  -- L'expéditeur est soit un compte, soit un visiteur qui laisse nom et email.
  CONSTRAINT ck_message_expediteur CHECK
    ((id_compte IS NOT NULL AND nom_expediteur IS NULL AND email_expediteur IS NULL)
     OR (id_compte IS NULL AND nom_expediteur IS NOT NULL AND email_expediteur IS NOT NULL)),
  CONSTRAINT ck_message_email CHECK (email_expediteur IS NULL OR email_expediteur LIKE '%_@_%._%'),
  CONSTRAINT ck_message_lu CHECK (est_lu IN (0, 1)),
  CONSTRAINT fk_message_production FOREIGN KEY (id_production)
    REFERENCES production (id_production) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_message_compte FOREIGN KEY (id_compte)
    REFERENCES compte (id_compte) ON DELETE CASCADE ON UPDATE CASCADE,
  INDEX idx_message_production (id_production, date_envoi)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Messages adressés aux auteurs d''une production';
