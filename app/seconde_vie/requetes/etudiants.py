"""Annuaire des étudiants et portfolio (requêtes Q3 de 05_requetes.sql)."""
from ..db import lire_tout, lire_un


def liste():
    return lire_tout("""
        SELECT e.id_etudiant, e.prenom, e.nom, f.sigle_filiere, f.nom_filiere, n.code_niveau,
               et.sigle AS sigle_etablissement, pa.nom_pays,
               (SELECT COUNT(*) FROM collaboration c JOIN production p ON p.id_production = c.id_production
                 WHERE c.id_etudiant = e.id_etudiant AND p.statut_validation = 'validee') AS nb_validees
          FROM etudiant e
          JOIN filiere f        ON f.id_filiere = e.id_filiere
          JOIN niveau_etude n   ON n.id_niveau = e.id_niveau
          JOIN departement dp   ON dp.id_departement = f.id_departement
          JOIN etablissement et ON et.id_etablissement = dp.id_etablissement
          JOIN pays pa          ON pa.id_pays = et.id_pays
         ORDER BY nb_validees DESC, e.nom, e.prenom""")


def profil(id_etudiant):
    """Q3.1 : l'établissement se lit par la chaîne filière, département, établissement."""
    return lire_un("""
        SELECT e.*, f.nom_filiere, f.sigle_filiere, n.libelle_niveau,
               et.nom_etablissement, et.sigle AS sigle_etablissement, pa.nom_pays
          FROM etudiant e
          JOIN filiere f        ON f.id_filiere = e.id_filiere
          JOIN niveau_etude n   ON n.id_niveau = e.id_niveau
          JOIN departement dp   ON dp.id_departement = f.id_departement
          JOIN etablissement et ON et.id_etablissement = dp.id_etablissement
          JOIN pays pa          ON pa.id_pays = et.id_pays
         WHERE e.id_etudiant = %s""", (id_etudiant,))


def competences(id_etudiant):
    return lire_tout("""
        SELECT c.categorie, c.nom_competence, ec.niveau_maitrise
          FROM etudiant_competence ec JOIN competence c ON c.id_competence = ec.id_competence
         WHERE ec.id_etudiant = %s
         ORDER BY FIELD(ec.niveau_maitrise, 'expert', 'avance', 'intermediaire', 'debutant'), c.nom_competence""",
                     (id_etudiant,))


def liens(id_etudiant):
    return lire_tout("SELECT type_lien, url FROM lien_portfolio WHERE id_etudiant = %s ORDER BY type_lien",
                     (id_etudiant,))


def productions(id_etudiant):
    return lire_tout("""
        SELECT p.id_production, p.code_production, p.titre, p.date_publication, p.statut_validation,
               p.niveau_acces, p.commentaire_validation, t.libelle_type, c.role_auteur, vc.numero_version AS version_courante,
               vis.nb_consultations, vis.nb_telechargements, vis.nb_citations
          FROM collaboration c
          JOIN production p                ON p.id_production = c.id_production
          JOIN type_production t           ON t.id_type = p.id_type
          LEFT JOIN v_version_courante vc  ON vc.id_production = p.id_production
          JOIN v_visibilite_production vis ON vis.id_production = p.id_production
         WHERE c.id_etudiant = %s
         ORDER BY p.date_publication DESC""", (id_etudiant,))


def synthese(id_etudiant):
    """Q3.5 : indicateurs façon Google Scholar, dont l'indice h."""
    return lire_un("""
        SELECT COUNT(*)                                  AS productions_validees,
               COALESCE(SUM(s.nb_consultations), 0)      AS consultations,
               COALESCE(SUM(s.nb_telechargements), 0)    AS telechargements,
               COALESCE(SUM(s.nb_citations), 0)          AS citations,
               COALESCE(MAX(CASE WHEN s.nb_citations >= s.rang THEN s.rang END), 0) AS indice_h
          FROM (SELECT vis.*, ROW_NUMBER() OVER (ORDER BY vis.nb_citations DESC) AS rang
                  FROM collaboration c
                  JOIN production p                ON p.id_production = c.id_production
                  JOIN v_visibilite_production vis ON vis.id_production = p.id_production
                 WHERE c.id_etudiant = %s AND p.statut_validation = 'validee') s""", (id_etudiant,))
