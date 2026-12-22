-- Seconde Vie (Groupe 6) : les 4 vues

SET NAMES utf8mb4;
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- Version courante de chaque production.
CREATE VIEW v_version_courante AS
SELECT v.id_production,
       v.id_version,
       v.numero_version,
       v.chemin_pdf,
       v.date_depot
  FROM version_production v
 WHERE v.est_courante = 1;

-- Indicateurs de visibilité calculés à partir du journal et des citations.
CREATE VIEW v_visibilite_production AS
SELECT p.id_production,
       COALESCE(i.nb_consultations, 0)   AS nb_consultations,
       COALESCE(i.nb_telechargements, 0) AS nb_telechargements,
       COALESCE(i.nb_partages, 0)        AS nb_partages,
       COALESCE(c.nb_citations, 0)       AS nb_citations
  FROM production p
  LEFT JOIN (SELECT id_production,
                    SUM(type_interaction = 'consultation')   AS nb_consultations,
                    SUM(type_interaction = 'telechargement') AS nb_telechargements,
                    SUM(type_interaction = 'partage')        AS nb_partages
               FROM interaction
              GROUP BY id_production) i ON i.id_production = p.id_production
  LEFT JOIN (SELECT id_production_citee, COUNT(*) AS nb_citations
               FROM citation
              GROUP BY id_production_citee) c ON c.id_production_citee = p.id_production;

-- Catalogue des personnes connectées : productions vérifiées ou publiées
-- sans vérification, publiques ou internes, avec leur contexte complet. Les productions restreintes n'y sont pas.
CREATE VIEW v_catalogue_interne AS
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
CREATE VIEW v_catalogue_public AS
SELECT c.*
  FROM v_catalogue_interne c
 WHERE c.niveau_acces = 'public';
