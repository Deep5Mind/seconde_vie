"""Recherche multi-critères dans le catalogue public (requête Q1 de 05_requetes.sql)."""
from ..db import lire_tout, lire_un, lire_valeur

TRIS = {
    "recent": "c.date_publication DESC, c.id_production DESC",
    "consultees": "c.nb_consultations DESC, c.date_publication DESC",
    "telechargees": "c.nb_telechargements DESC, c.date_publication DESC",
    "citees": "c.nb_citations DESC, c.nb_consultations DESC",
    "titre": "c.titre ASC",
}


def _vue(connecte):
    """RG-26 : une personne connectée voit aussi les productions internes."""
    return "v_catalogue_interne" if connecte else "v_catalogue_public"


def rechercher(filtres, page=1, par_page=9, connecte=False):
    """Renvoie (résultats de la page, nombre total) pour les filtres donnés.

    filtres : dict avec les clés facultatives q, pays, pays_etudie,
    etablissement, domaine, type, mot_cle, langue, annee, tri.
    Chaque filtre vide est ignoré ; les valeurs sont toujours liées (%s).
    """
    conditions, params = [], []

    if filtres.get("q"):
        # Recherche plein texte (index FULLTEXT) complétée par un LIKE pour
        # les mots courts que l'index ignore (moins de 3 caractères).
        conditions.append("(MATCH (p.titre, p.resume) AGAINST (%s IN NATURAL LANGUAGE MODE)"
                          " OR p.titre LIKE %s)")
        params += [filtres["q"], f"%{filtres['q']}%"]
    if filtres.get("pays"):
        conditions.append("pa.code_iso = %s")
        params.append(filtres["pays"])
    if filtres.get("etablissement"):
        conditions.append("c.id_etablissement = %s")
        params.append(filtres["etablissement"])
    if filtres.get("domaine"):
        # un grand domaine inclut ses sous-domaines (association réflexive)
        conditions.append("(c.id_domaine = %s OR c.id_domaine IN "
                          "(SELECT id_domaine FROM domaine_etude WHERE id_domaine_parent = %s))")
        params += [filtres["domaine"], filtres["domaine"]]
    if filtres.get("type"):
        conditions.append("t.code_type = %s")
        params.append(filtres["type"])
    if filtres.get("langue"):
        conditions.append("c.langue = %s")
        params.append(filtres["langue"])
    if filtres.get("annee"):
        conditions.append("c.annee_publication = %s")
        params.append(filtres["annee"])
    if filtres.get("mot_cle"):
        conditions.append("""EXISTS (SELECT 1 FROM production_mot_cle pm
                                       JOIN mot_cle m ON m.id_mot_cle = pm.id_mot_cle
                                      WHERE pm.id_production = c.id_production AND m.libelle = %s)""")
        params.append(filtres["mot_cle"])
    if filtres.get("pays_etudie"):
        conditions.append("""EXISTS (SELECT 1 FROM couverture_geographique cg
                                       JOIN pays pe ON pe.id_pays = cg.id_pays
                                      WHERE cg.id_production = c.id_production AND pe.code_iso = %s)""")
        params.append(filtres["pays_etudie"])

    where = ("WHERE " + " AND ".join(conditions)) if conditions else ""
    base = f"""
        FROM {_vue(connecte)} c
        JOIN production p      ON p.id_production = c.id_production
        JOIN type_production t ON t.id_type = c.id_type
        JOIN pays pa           ON pa.id_pays = c.id_pays
        {where}"""

    total = lire_valeur("SELECT COUNT(*) AS n " + base, params)
    ordre = TRIS.get(filtres.get("tri"), TRIS["recent"])
    lignes = lire_tout(f"""
        SELECT c.*, t.code_type,
               (SELECT GROUP_CONCAT(CONCAT(e.prenom, ' ', e.nom) ORDER BY co.ordre_auteur SEPARATOR ', ')
                  FROM collaboration co JOIN etudiant e ON e.id_etudiant = co.id_etudiant
                 WHERE co.id_production = c.id_production) AS auteurs,
               (SELECT GROUP_CONCAT(m.libelle ORDER BY m.libelle SEPARATOR '|')
                  FROM production_mot_cle pm JOIN mot_cle m ON m.id_mot_cle = pm.id_mot_cle
                 WHERE pm.id_production = c.id_production) AS mots_cles
        {base}
        ORDER BY {ordre}
        LIMIT %s OFFSET %s""", params + [par_page, (page - 1) * par_page])
    return lignes, total


def chiffres_cles(connecte=False):
    """Bandeau de la page d'accueil, compté sur ce que la personne peut voir."""
    vue = _vue(connecte)
    return lire_un(f"""
        SELECT (SELECT COUNT(*) FROM {vue})                                       AS productions,
               (SELECT COUNT(DISTINCT co.id_etudiant) FROM collaboration co
                  JOIN {vue} c ON c.id_production = co.id_production)             AS etudiants,
               (SELECT COUNT(DISTINCT id_etablissement) FROM {vue})               AS etablissements,
               (SELECT COUNT(DISTINCT cg.id_pays) FROM couverture_geographique cg
                  JOIN {vue} c ON c.id_production = cg.id_production)             AS pays_couverts,
               (SELECT COUNT(*) FROM version_production v
                  JOIN {vue} c ON c.id_production = v.id_production)              AS versions""")
