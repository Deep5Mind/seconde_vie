"""Listes de référence pour les filtres et les formulaires."""
from ..db import lire_tout


def pays_etablissements():
    """Pays qui comptent au moins un établissement."""
    return lire_tout("""
        SELECT DISTINCT pa.code_iso, pa.nom_pays
          FROM pays pa JOIN etablissement e ON e.id_pays = pa.id_pays
         ORDER BY pa.nom_pays""")


def tous_les_pays():
    return lire_tout("SELECT id_pays, code_iso, nom_pays, sous_region FROM pays ORDER BY nom_pays")


def pays_etudies():
    """Pays étudiés par au moins une production en ligne (filtre de la recherche)."""
    return lire_tout("""
        SELECT DISTINCT pa.code_iso, pa.nom_pays
          FROM couverture_geographique cg
          JOIN pays pa               ON pa.id_pays = cg.id_pays
          JOIN v_catalogue_interne c ON c.id_production = cg.id_production
         ORDER BY pa.nom_pays""")


def etablissements():
    return lire_tout("""
        SELECT e.id_etablissement, e.nom_etablissement, e.sigle, pa.nom_pays
          FROM etablissement e JOIN pays pa ON pa.id_pays = e.id_pays
         ORDER BY e.sigle""")


def domaines():
    """Domaines ordonnés : chaque grand domaine suivi de ses sous-domaines."""
    return lire_tout("""
        SELECT d.id_domaine, d.nom_domaine, d.id_domaine_parent,
               COALESCE(dp.nom_domaine, d.nom_domaine) AS grand_domaine
          FROM domaine_etude d
          LEFT JOIN domaine_etude dp ON dp.id_domaine = d.id_domaine_parent
         ORDER BY grand_domaine, d.id_domaine_parent IS NOT NULL, d.nom_domaine""")


def types_production():
    return lire_tout("SELECT id_type, code_type, libelle_type FROM type_production ORDER BY libelle_type")


def mots_cles_utilises():
    return lire_tout("""
        SELECT m.libelle, COUNT(*) AS nb
          FROM mot_cle m
          JOIN production_mot_cle pm ON pm.id_mot_cle = m.id_mot_cle
          JOIN v_catalogue_public c  ON c.id_production = pm.id_production
         GROUP BY m.id_mot_cle, m.libelle
         ORDER BY m.libelle""")


def filieres():
    """Formations proposées à l'inscription, rangées par établissement."""
    return lire_tout("""
        SELECT f.id_filiere, f.nom_filiere,
               CONCAT(COALESCE(et.sigle, et.nom_etablissement), ' (', pa.nom_pays, ')') AS ecole
          FROM filiere f
          JOIN departement dp   ON dp.id_departement = f.id_departement
          JOIN etablissement et ON et.id_etablissement = dp.id_etablissement
          JOIN pays pa          ON pa.id_pays = et.id_pays
         ORDER BY ecole, f.nom_filiere""")


def niveaux():
    return lire_tout("SELECT id_niveau, libelle_niveau FROM niveau_etude ORDER BY ordre_niveau")


def annees_publication():
    return [r["annee"] for r in lire_tout(
        "SELECT DISTINCT YEAR(date_publication) AS annee FROM production "
        "WHERE statut_validation IN ('publiee', 'validee') ORDER BY annee DESC")]
