"""Mini tableau de bord (requêtes Q4 et Q5 de 05_requetes.sql)."""
from ..db import lire_tout, lire_un


def indicateurs():
    return lire_un("""
        SELECT (SELECT COUNT(*) FROM production)                                         AS deposees,
               (SELECT COUNT(*) FROM production WHERE statut_validation = 'validee')    AS validees,
               (SELECT COUNT(*) FROM production WHERE statut_validation = 'publiee')    AS non_verifiees,
               (SELECT COUNT(*) FROM production
                 WHERE statut_validation IN ('soumise', 'en_revision'))                  AS en_attente,
               (SELECT COUNT(*) FROM interaction WHERE type_interaction = 'consultation')   AS consultations,
               (SELECT COUNT(*) FROM interaction WHERE type_interaction = 'telechargement') AS telechargements,
               (SELECT COUNT(*) FROM citation)                                          AS citations""")


def top_consultees(n=5):
    return lire_tout("""
        SELECT id_production, code_production, titre, sigle_etablissement,
               nb_consultations, nb_telechargements, nb_citations
          FROM v_catalogue_public
         ORDER BY nb_consultations DESC LIMIT %s""", (n,))


def par_pays():
    return lire_tout("""
        SELECT pa.nom_pays AS libelle, COUNT(*) AS valeur
          FROM production p
          JOIN etablissement e ON e.id_etablissement = p.id_etablissement
          JOIN pays pa         ON pa.id_pays = e.id_pays
         WHERE p.statut_validation IN ('publiee', 'validee')
         GROUP BY pa.id_pays, pa.nom_pays ORDER BY valeur DESC, libelle""")


def pays_etudies():
    return lire_tout("""
        SELECT pa.nom_pays AS libelle, COUNT(*) AS valeur
          FROM couverture_geographique cg
          JOIN pays pa      ON pa.id_pays = cg.id_pays
          JOIN production p ON p.id_production = cg.id_production
         WHERE p.statut_validation IN ('publiee', 'validee')
         GROUP BY pa.id_pays, pa.nom_pays ORDER BY valeur DESC, libelle""")


def par_domaine():
    return lire_tout("""
        SELECT COALESCE(dp.nom_domaine, d.nom_domaine) AS libelle, COUNT(*) AS valeur
          FROM production p
          JOIN domaine_etude d       ON d.id_domaine = p.id_domaine
          LEFT JOIN domaine_etude dp ON dp.id_domaine = d.id_domaine_parent
         WHERE p.statut_validation IN ('publiee', 'validee')
         GROUP BY COALESCE(dp.nom_domaine, d.nom_domaine) ORDER BY valeur DESC, libelle""")


def par_type():
    return lire_tout("""
        SELECT t.libelle_type AS libelle, COUNT(*) AS valeur
          FROM production p JOIN type_production t ON t.id_type = p.id_type
         WHERE p.statut_validation IN ('publiee', 'validee')
         GROUP BY t.id_type, t.libelle_type ORDER BY valeur DESC, libelle""")


def audience_par_pays(n=8):
    return lire_tout("""
        SELECT COALESCE(code_pays_visiteur, '??') AS libelle, COUNT(*) AS valeur
          FROM interaction WHERE type_interaction = 'consultation'
         GROUP BY code_pays_visiteur ORDER BY valeur DESC LIMIT %s""", (n,))
