-- =====================================================================
--  SECONDE VIE : requêtes utiles pour l'équipe de développement
-- ---------------------------------------------------------------------
--  Équipe      : Groupe 6 (groupe6), ISE 2, ENSAE Dakar, 2026-2027
--  Fichier     : sql/05_requetes.sql (base déjà créée et remplie)
--  SGBD cible  : MariaDB 10.4 (XAMPP)
--  Lancement   : mysql -u <utilisateur> -p --table seconde_vie -e "SOURCE 05_requetes.sql"
--
--  Les paramètres sont passés par des variables de session (@...) : on
--  les modifie en tête de chaque requête pour tester d'autres cas. Une
--  variable à NULL désactive le filtre correspondant. L'application
--  Python reprend les mêmes requêtes avec des paramètres liés (%s).
--
--  Sommaire
--    Q1  Recherche multi-critères dans le catalogue public
--    Q2  Fiche détaillée d'une production (7 requêtes)
--    Q3  Portfolio complet d'un étudiant (5 requêtes)
--    Q4  Classements : productions les plus consultées, téléchargées, citées
--    Q5  Statistiques agrégées (pays, établissement, domaine, type, audience)
--    Q6  Mises à jour : validation, nouvelle version, compteurs
--    Q7  Contrôles de cohérence (chaque requête doit renvoyer 0 ligne)
-- =====================================================================

SET NAMES utf8mb4;


-- =====================================================================
--  Q1. RECHERCHE MULTI-CRITÈRES
-- =====================================================================

-- Q1.1 Recherche combinée : pays de l'établissement, établissement,
-- domaine (sous-domaines compris), type, mot-clé, pays étudié et texte
-- libre. Seules les productions en ligne (statut publiee ou validee) et
-- publiques sont visibles ; pour
-- une personne connectée, remplacer la vue par v_catalogue_interne.
SET @code_pays        = 'SN';     -- pays de l'établissement (ISO), NULL = tous
SET @id_etablissement = NULL;     -- ex. 1 pour l'ENSAE
SET @id_domaine       = 1;        -- 1 = Économie, avec tous ses sous-domaines
SET @code_type        = NULL;     -- ex. 'memoire', 'application', 'jeu_donnees'
SET @mot_cle          = NULL;     -- ex. 'chômage des jeunes'
SET @code_pays_etudie = NULL;     -- pays couvert par l'étude, ex. 'CM'
SET @texte            = NULL;     -- texte cherché dans le titre et le résumé

SELECT c.code_production,
       c.titre,
       c.libelle_type,
       c.nom_domaine,
       c.sigle_etablissement,
       c.nom_pays,
       c.annee_publication,
       c.version_courante,
       c.nb_consultations
  FROM v_catalogue_public c
  JOIN type_production t ON t.id_type = c.id_type
  JOIN pays pa           ON pa.id_pays = c.id_pays
 WHERE (@code_pays IS NULL OR pa.code_iso = @code_pays)
   AND (@id_etablissement IS NULL OR c.id_etablissement = @id_etablissement)
   AND (@id_domaine IS NULL
        OR c.id_domaine = @id_domaine
        OR c.id_domaine IN (SELECT d.id_domaine FROM domaine_etude d
                             WHERE d.id_domaine_parent = @id_domaine))
   AND (@code_type IS NULL OR t.code_type = @code_type)
   AND (@mot_cle IS NULL OR EXISTS
          (SELECT 1 FROM production_mot_cle pm
             JOIN mot_cle m ON m.id_mot_cle = pm.id_mot_cle
            WHERE pm.id_production = c.id_production AND m.libelle = @mot_cle))
   AND (@code_pays_etudie IS NULL OR EXISTS
          (SELECT 1 FROM couverture_geographique cg
             JOIN pays pe ON pe.id_pays = cg.id_pays
            WHERE cg.id_production = c.id_production AND pe.code_iso = @code_pays_etudie))
   AND (@texte IS NULL
        OR c.titre  LIKE CONCAT('%', @texte, '%')
        OR c.resume LIKE CONCAT('%', @texte, '%'))
 ORDER BY c.date_publication DESC;

-- Q1.2 Recherche plein texte classée par pertinence (index FULLTEXT
-- ft_production_texte sur titre et résumé).
SET @texte = 'prix marchés';
SELECT p.code_production,
       p.titre,
       ROUND(MATCH (p.titre, p.resume) AGAINST (@texte IN NATURAL LANGUAGE MODE), 3) AS pertinence
  FROM production p
 WHERE p.statut_validation IN ('publiee', 'validee')
   AND p.niveau_acces = 'public'
   AND MATCH (p.titre, p.resume) AGAINST (@texte IN NATURAL LANGUAGE MODE)
 ORDER BY pertinence DESC;

-- Q1.3 Productions portant sur un pays donné, quel que soit le pays de
-- l'établissement (ex. : le Cameroun étudié depuis Dakar ou Yaoundé).
SET @code_pays_etudie = 'CM';
SELECT p.code_production, p.titre, e.sigle AS etablissement, pe.nom_pays AS pays_etablissement
  FROM production p
  JOIN couverture_geographique cg ON cg.id_production = p.id_production
  JOIN pays pc                    ON pc.id_pays = cg.id_pays
  JOIN etablissement e            ON e.id_etablissement = p.id_etablissement
  JOIN pays pe                    ON pe.id_pays = e.id_pays
 WHERE pc.code_iso = @code_pays_etudie
   AND p.statut_validation IN ('publiee', 'validee')
   AND p.niveau_acces = 'public'
 ORDER BY p.date_publication;


-- =====================================================================
--  Q2. FICHE DÉTAILLÉE D'UNE PRODUCTION
--  (exemple : production 1, mémoire sur le chômage des jeunes au Sénégal)
-- =====================================================================
SET @id_production = 1;

-- Q2.1 Notice descriptive, version courante et indicateurs de visibilité.
SELECT p.code_production, p.titre, p.resume, p.date_publication, p.langue, p.licence,
       p.statut_validation, p.niveau_acces, t.libelle_type, d.nom_domaine,
       e.nom_etablissement, pa.nom_pays,
       pr.nom_projet,
       CONCAT(en.titre, ' ', en.prenom, ' ', en.nom) AS validateur, p.date_validation,
       vc.numero_version AS version_courante, vc.chemin_pdf, vc.date_depot AS date_version_courante,
       vis.nb_consultations, vis.nb_telechargements, vis.nb_partages, vis.nb_citations
  FROM production p
  JOIN type_production t           ON t.id_type = p.id_type
  JOIN domaine_etude d             ON d.id_domaine = p.id_domaine
  JOIN etablissement e             ON e.id_etablissement = p.id_etablissement
  JOIN pays pa                     ON pa.id_pays = e.id_pays
  LEFT JOIN projet_collectif pr    ON pr.id_projet = p.id_projet
  LEFT JOIN encadreur en           ON en.id_encadreur = p.id_validateur
  LEFT JOIN v_version_courante vc  ON vc.id_production = p.id_production
  JOIN v_visibilite_production vis ON vis.id_production = p.id_production
 WHERE p.id_production = @id_production;

-- Q2.2 Historique complet des versions (de la plus récente à la plus
-- ancienne), avec le nombre de téléchargements de chacune.
SELECT v.numero_version,
       v.date_depot,
       IF(v.est_courante = 1, 'oui', 'non') AS courante,
       v.note_modification,
       CONCAT(et.prenom, ' ', et.nom) AS deposant,
       v.taille_ko,
       (SELECT COUNT(*) FROM interaction i
         WHERE i.id_version = v.id_version
           AND i.type_interaction = 'telechargement') AS nb_telechargements
  FROM version_production v
  JOIN etudiant et ON et.id_etudiant = v.id_deposant
 WHERE v.id_production = @id_production
 ORDER BY v.date_depot DESC;

-- Q2.3 Auteurs, coauteurs et membres d'équipe, dans l'ordre de signature.
SELECT c.ordre_auteur, CONCAT(e.prenom, ' ', e.nom) AS etudiant, c.role_auteur,
       f.sigle_filiere AS filiere, et.sigle AS etablissement
  FROM collaboration c
  JOIN etudiant e       ON e.id_etudiant = c.id_etudiant
  JOIN filiere f        ON f.id_filiere = e.id_filiere
  JOIN departement dp   ON dp.id_departement = f.id_departement
  JOIN etablissement et ON et.id_etablissement = dp.id_etablissement
 WHERE c.id_production = @id_production
 ORDER BY c.ordre_auteur;

-- Q2.4 Encadreurs et rôle de chacun.
SELECT CONCAT(en.titre, ' ', en.prenom, ' ', en.nom) AS encadreur,
       enc.role_encadrant,
       en.fonction,
       COALESCE(et.sigle, en.organisme_externe) AS rattachement
  FROM encadrement enc
  JOIN encadreur en          ON en.id_encadreur = enc.id_encadreur
  LEFT JOIN etablissement et ON et.id_etablissement = en.id_etablissement
 WHERE enc.id_production = @id_production
 ORDER BY FIELD(enc.role_encadrant, 'directeur', 'co_encadrant', 'maitre_stage', 'rapporteur');

-- Q2.5 Ressources associées (code, application, jeu de données...).
SELECT r.type_ressource, r.libelle, r.url, r.format, r.licence
  FROM ressource r
 WHERE r.id_production = @id_production
 ORDER BY r.type_ressource;

-- Q2.6 Mots-clés et pays couverts, en une ligne chacun.
SELECT (SELECT GROUP_CONCAT(m.libelle ORDER BY m.libelle SEPARATOR ', ')
          FROM production_mot_cle pm JOIN mot_cle m ON m.id_mot_cle = pm.id_mot_cle
         WHERE pm.id_production = @id_production) AS mots_cles,
       (SELECT GROUP_CONCAT(pa.nom_pays ORDER BY pa.nom_pays SEPARATOR ', ')
          FROM couverture_geographique cg JOIN pays pa ON pa.id_pays = cg.id_pays
         WHERE cg.id_production = @id_production) AS pays_couverts;

-- Q2.7 Citations reçues : par une production de la base ou par une
-- référence externe.
SELECT ci.date_citation,
       COALESCE(CONCAT(pc.code_production, ' ', pc.titre), ci.reference_externe) AS cite_par,
       IF(ci.id_production_citante IS NULL, 'externe', 'interne') AS origine
  FROM citation ci
  LEFT JOIN production pc ON pc.id_production = ci.id_production_citante
 WHERE ci.id_production_citee = @id_production
 ORDER BY ci.date_citation;


-- =====================================================================
--  Q3. PORTFOLIO COMPLET D'UN ÉTUDIANT
--  (exemple : étudiant 5, chef du projet PrixMarchés)
-- =====================================================================
SET @id_etudiant = 5;

-- Q3.1 Profil : l'établissement est obtenu par la chaîne
-- filière -> département -> établissement -> pays (il n'est pas recopié
-- dans la table etudiant, ce qui respecterait mal la 3FN).
SELECT CONCAT(e.prenom, ' ', e.nom) AS etudiant, e.email, e.biographie,
       f.nom_filiere, n.libelle_niveau, e.annee_entree,
       et.nom_etablissement, pa.nom_pays
  FROM etudiant e
  JOIN filiere f        ON f.id_filiere = e.id_filiere
  JOIN niveau_etude n   ON n.id_niveau = e.id_niveau
  JOIN departement dp   ON dp.id_departement = f.id_departement
  JOIN etablissement et ON et.id_etablissement = dp.id_etablissement
  JOIN pays pa          ON pa.id_pays = et.id_pays
 WHERE e.id_etudiant = @id_etudiant;

-- Q3.2 Compétences déclarées.
SELECT c.categorie, c.nom_competence, ec.niveau_maitrise
  FROM etudiant_competence ec
  JOIN competence c ON c.id_competence = ec.id_competence
 WHERE ec.id_etudiant = @id_etudiant
 ORDER BY c.categorie, c.nom_competence;

-- Q3.3 Liens de portfolio (GitHub, LinkedIn, Kaggle...).
SELECT type_lien, url FROM lien_portfolio WHERE id_etudiant = @id_etudiant ORDER BY type_lien;

-- Q3.4 Productions de l'étudiant, avec son rôle et la visibilité de chacune.
SELECT p.code_production, p.titre, t.libelle_type, c.role_auteur, p.statut_validation,
       vc.numero_version AS version_courante,
       vis.nb_consultations, vis.nb_telechargements, vis.nb_citations
  FROM collaboration c
  JOIN production p                ON p.id_production = c.id_production
  JOIN type_production t           ON t.id_type = p.id_type
  LEFT JOIN v_version_courante vc  ON vc.id_production = p.id_production
  JOIN v_visibilite_production vis ON vis.id_production = p.id_production
 WHERE c.id_etudiant = @id_etudiant
 ORDER BY p.date_publication DESC;

-- Q3.5 Synthèse façon Google Scholar : nombre de productions en ligne,
-- consultations, téléchargements, citations et indice h (h productions
-- citées au moins h fois). Fonctions de fenêtrage : MariaDB 10.2 et plus.
SELECT COUNT(*)                     AS productions_en_ligne,
       SUM(s.nb_consultations)      AS consultations,
       SUM(s.nb_telechargements)    AS telechargements,
       SUM(s.nb_citations)          AS citations,
       COALESCE(MAX(CASE WHEN s.nb_citations >= s.rang THEN s.rang END), 0) AS indice_h
  FROM (SELECT vis.*,
               ROW_NUMBER() OVER (ORDER BY vis.nb_citations DESC) AS rang
          FROM collaboration c
          JOIN production p                ON p.id_production = c.id_production
          JOIN v_visibilite_production vis ON vis.id_production = p.id_production
         WHERE c.id_etudiant = @id_etudiant
           AND p.statut_validation IN ('publiee', 'validee')) s;


-- =====================================================================
--  Q4. CLASSEMENTS
-- =====================================================================

-- Q4.1 Les dix productions les plus consultées (RANK gère les ex aequo).
SELECT RANK() OVER (ORDER BY c.nb_consultations DESC) AS rang,
       c.code_production, c.titre, c.sigle_etablissement, c.nb_consultations
  FROM v_catalogue_public c
 ORDER BY rang
 LIMIT 10;

-- Q4.2 Les dix productions les plus téléchargées, avec le taux de
-- conversion consultation -> téléchargement.
SELECT RANK() OVER (ORDER BY c.nb_telechargements DESC) AS rang,
       c.code_production, c.titre, c.nb_telechargements,
       ROUND(100 * c.nb_telechargements / NULLIF(c.nb_consultations, 0), 1) AS taux_telechargement_pct
  FROM v_catalogue_public c
 ORDER BY rang
 LIMIT 10;

-- Q4.3 Les productions les plus citées (citations internes et externes).
SELECT RANK() OVER (ORDER BY c.nb_citations DESC) AS rang,
       c.code_production, c.titre, c.nb_citations
  FROM v_catalogue_public c
 WHERE c.nb_citations > 0
 ORDER BY rang;

-- Q4.4 Productions les plus consultées sur les 90 derniers jours
-- (fenêtre glissante, utile pour la page d'accueil « tendances »).
SELECT p.code_production, p.titre, COUNT(*) AS consultations_90j
  FROM interaction i
  JOIN production p ON p.id_production = i.id_production
 WHERE i.type_interaction = 'consultation'
   AND p.niveau_acces = 'public'
   AND i.date_interaction >= DATE_SUB(CURDATE(), INTERVAL 90 DAY)
 GROUP BY p.id_production, p.code_production, p.titre
 ORDER BY consultations_90j DESC
 LIMIT 5;


-- =====================================================================
--  Q5. STATISTIQUES AGRÉGÉES
-- =====================================================================

-- Q5.1 Par pays de l'établissement : productions déposées, validées,
-- taux de validation et audience.
SELECT pa.nom_pays,
       COUNT(p.id_production)                              AS productions,
       SUM(p.statut_validation = 'validee')                AS validees,
       ROUND(100 * SUM(p.statut_validation = 'validee') / COUNT(p.id_production), 1) AS taux_validation_pct,
       SUM(vis.nb_consultations)                           AS consultations,
       SUM(vis.nb_telechargements)                         AS telechargements
  FROM production p
  JOIN etablissement e             ON e.id_etablissement = p.id_etablissement
  JOIN pays pa                     ON pa.id_pays = e.id_pays
  JOIN v_visibilite_production vis ON vis.id_production = p.id_production
 GROUP BY pa.id_pays, pa.nom_pays
 ORDER BY productions DESC, pa.nom_pays;

-- Q5.2 Par établissement : productions validées, étudiants auteurs
-- distincts et citations reçues.
SELECT e.sigle, e.nom_etablissement,
       COUNT(p.id_production)                  AS productions_validees,
       (SELECT COUNT(DISTINCT c.id_etudiant)
          FROM collaboration c
          JOIN production p2 ON p2.id_production = c.id_production
         WHERE p2.id_etablissement = e.id_etablissement
           AND p2.statut_validation = 'validee') AS etudiants_auteurs,
       COALESCE(SUM(vis.nb_citations), 0)      AS citations
  FROM etablissement e
  LEFT JOIN production p ON p.id_etablissement = e.id_etablissement
                        AND p.statut_validation = 'validee'
  LEFT JOIN v_visibilite_production vis ON vis.id_production = p.id_production
 GROUP BY e.id_etablissement, e.sigle, e.nom_etablissement
 ORDER BY productions_validees DESC, e.sigle;

-- Q5.3 Par grand domaine (domaine parent) et sous-domaine, avec sous-totaux
-- (WITH ROLLUP ajoute une ligne de total par grand domaine et un total général).
SELECT COALESCE(dp.nom_domaine, d.nom_domaine) AS grand_domaine,
       d.nom_domaine                            AS sous_domaine,
       COUNT(*)                                 AS productions_validees
  FROM production p
  JOIN domaine_etude d       ON d.id_domaine = p.id_domaine
  LEFT JOIN domaine_etude dp ON dp.id_domaine = d.id_domaine_parent
 WHERE p.statut_validation = 'validee'
 GROUP BY COALESCE(dp.nom_domaine, d.nom_domaine), d.nom_domaine WITH ROLLUP;

-- Q5.4 Par type de production et par année de publication.
SELECT t.libelle_type, YEAR(p.date_publication) AS annee, COUNT(*) AS productions
  FROM production p
  JOIN type_production t ON t.id_type = p.id_type
 GROUP BY t.libelle_type, YEAR(p.date_publication)
 ORDER BY t.libelle_type, annee;

-- Q5.5 Pays les plus étudiés (couverture géographique des productions validées).
SELECT pa.nom_pays, pa.sous_region, COUNT(*) AS productions_portant_sur_le_pays
  FROM couverture_geographique cg
  JOIN pays pa       ON pa.id_pays = cg.id_pays
  JOIN production p  ON p.id_production = cg.id_production
 WHERE p.statut_validation = 'validee'
 GROUP BY pa.id_pays, pa.nom_pays, pa.sous_region
 ORDER BY productions_portant_sur_le_pays DESC, pa.nom_pays;

-- Q5.6 Audience par pays des visiteurs et par type d'interaction.
SELECT COALESCE(i.code_pays_visiteur, '??') AS pays_visiteur,
       SUM(i.type_interaction = 'consultation')   AS consultations,
       SUM(i.type_interaction = 'telechargement') AS telechargements,
       SUM(i.type_interaction = 'partage')        AS partages
  FROM interaction i
 GROUP BY i.code_pays_visiteur
 ORDER BY consultations DESC;

-- Q5.7 Évolution mensuelle des consultations sur l'année 2026.
SELECT DATE_FORMAT(i.date_interaction, '%Y-%m') AS mois, COUNT(*) AS consultations
  FROM interaction i
 WHERE i.type_interaction = 'consultation'
   AND i.date_interaction >= '2026-01-01' AND i.date_interaction < '2027-01-01'
 GROUP BY DATE_FORMAT(i.date_interaction, '%Y-%m')
 ORDER BY mois;

-- Q5.8 Canaux de partage les plus utilisés.
SELECT canal_partage, COUNT(*) AS partages
  FROM interaction
 WHERE type_interaction = 'partage'
 GROUP BY canal_partage
 ORDER BY partages DESC;


-- =====================================================================
--  Q6. REQUÊTES DE MISE À JOUR
--  Pour laisser la base dans l'état du jeu d'essai, chaque transaction de
--  démonstration se termine par ROLLBACK. En exploitation, on termine
--  par COMMIT (c'est ce que fait l'application).
-- =====================================================================

-- Q6.1 Validation d'une production par l'un de ses encadreurs (RG-14).
-- Production 13 (crédit des PME en Côte d'Ivoire), encadrée par
-- l'encadreur 5 (Pr YAO).
START TRANSACTION;
UPDATE production
   SET statut_validation      = 'validee',
       id_validateur          = 5,
       date_validation        = NOW(),
       commentaire_validation = 'Travail conforme ; diffusion autorisée.'
 WHERE id_production = 13
   AND statut_validation IN ('soumise', 'en_revision');
SELECT id_production, statut_validation, id_validateur FROM production WHERE id_production = 13;
ROLLBACK;

-- Q6.1 bis Demande de révision (sans validateur obligatoire).
START TRANSACTION;
UPDATE production
   SET statut_validation = 'en_revision',
       commentaire_validation = 'Préciser la stratégie d''identification.'
 WHERE id_production = 13;
ROLLBACK;

-- Q6.2 Ajout d'une nouvelle version en basculant est_courante.
-- Les deux ordres forment une seule transaction : soit la nouvelle
-- version devient courante et l'ancienne cesse de l'être, soit rien ne
-- change. L'index unique uq_version_courante interdit de toute façon
-- deux versions courantes pour une même production.
SET @id_production = 2;          -- analyse sur l'eau potable au Cameroun
SET @id_deposant   = 3;          -- Christelle NGONO ESSOMBA, auteure principale
START TRANSACTION;
UPDATE version_production
   SET est_courante = 0
 WHERE id_production = @id_production
   AND est_courante = 1;
INSERT INTO version_production
       (id_production, numero_version, chemin_pdf, taille_ko, note_modification, est_courante, id_deposant)
VALUES (@id_production, 'v2.0', 'depots/SV-2026-0003/SV-2026-0003_v2.0.pdf', 1720,
        'Intégration de la dernière vague de l''EDS et ajout d''une analyse par quintile de richesse.', 1, @id_deposant);
SELECT numero_version, est_courante, date_depot
  FROM version_production WHERE id_production = @id_production ORDER BY date_depot;
ROLLBACK;

-- Q6.3 Incrémentation du compteur de consultations : on enregistre un
-- événement dans le journal, et le compteur de la vue
-- v_visibilite_production augmente de 1. Aucune valeur n'est écrasée.
-- id_compte reste vide pour un visiteur non connecté.
START TRANSACTION;
SELECT nb_consultations AS avant FROM v_visibilite_production WHERE id_production = 1;
INSERT INTO interaction (type_interaction, code_pays_visiteur, id_production, id_compte)
VALUES ('consultation', 'SN', 1, 2);
SELECT nb_consultations AS apres FROM v_visibilite_production WHERE id_production = 1;
ROLLBACK;

-- Q6.4 Incrémentation du compteur de téléchargements : le téléchargement
-- est rattaché à la version courante de la production.
START TRANSACTION;
INSERT INTO interaction (type_interaction, code_pays_visiteur, id_production, id_version)
SELECT 'telechargement', 'CM', vc.id_production, vc.id_version
  FROM v_version_courante vc
 WHERE vc.id_production = 1;
SELECT nb_telechargements FROM v_visibilite_production WHERE id_production = 1;
ROLLBACK;

-- Q6.5 Enregistrement d'un partage (le canal est obligatoire, RG-21).
START TRANSACTION;
INSERT INTO interaction (type_interaction, canal_partage, id_production)
VALUES ('partage', 'whatsapp', 3);
ROLLBACK;

-- Q6.6 Ajout d'un mot-clé à une production sans créer de doublon dans le
-- vocabulaire (le libellé est unique : INSERT IGNORE ne recrée pas un
-- mot-clé existant).
START TRANSACTION;
INSERT IGNORE INTO mot_cle (libelle) VALUES ('emploi informel');
INSERT IGNORE INTO production_mot_cle (id_production, id_mot_cle)
SELECT 1, id_mot_cle FROM mot_cle WHERE libelle = 'emploi informel';
ROLLBACK;


-- =====================================================================
--  Q7. CONTRÔLES DE COHÉRENCE
--  Chaque requête doit renvoyer un effectif nul sur une base saine.
-- =====================================================================

-- Q7.1 Productions déposées (au moins une version) sans version courante.
SELECT 'Q7.1 sans version courante' AS controle, COUNT(*) AS anomalies
  FROM production p
 WHERE EXISTS (SELECT 1 FROM version_production v WHERE v.id_production = p.id_production)
   AND NOT EXISTS (SELECT 1 FROM version_production v
                    WHERE v.id_production = p.id_production AND v.est_courante = 1)
UNION ALL
-- Q7.2 Productions sans auteur principal.
SELECT 'Q7.2 sans auteur principal', COUNT(*)
  FROM production p
 WHERE NOT EXISTS (SELECT 1 FROM collaboration c
                    WHERE c.id_production = p.id_production AND c.role_auteur = 'auteur_principal')
UNION ALL
-- Q7.3 Productions validées sans version déposée.
SELECT 'Q7.3 validee sans version', COUNT(*)
  FROM production p
 WHERE p.statut_validation = 'validee'
   AND NOT EXISTS (SELECT 1 FROM version_production v WHERE v.id_production = p.id_production)
UNION ALL
-- Q7.4 Validateurs qui n'encadrent pas la production et ne sont pas administrateurs.
SELECT 'Q7.4 validateur non habilite', COUNT(*)
  FROM production p
 WHERE p.id_validateur IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM encadrement e
                    WHERE e.id_production = p.id_production AND e.id_encadreur = p.id_validateur)
   AND NOT EXISTS (SELECT 1 FROM compte c
                    WHERE c.id_encadreur = p.id_validateur AND c.est_admin = 1)
UNION ALL
-- Q7.5 Interactions sur une production qui n'est pas en ligne.
SELECT 'Q7.5 interaction hors catalogue', COUNT(*)
  FROM interaction i
  JOIN production p ON p.id_production = i.id_production
 WHERE p.statut_validation NOT IN ('publiee', 'validee')
UNION ALL
-- Q7.6 Téléchargements datés avant le dépôt de la version téléchargée.
SELECT 'Q7.6 telechargement anterieur au depot', COUNT(*)
  FROM interaction i
  JOIN version_production v ON v.id_version = i.id_version
 WHERE i.date_interaction < v.date_depot;

-- Fin de 05_requetes.sql
