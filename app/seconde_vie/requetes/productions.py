"""Fiche détaillée, dépôt, nouvelle version, validation et journal de visibilité.

Les requêtes reprennent celles de 05_requetes.sql (sections Q2 et Q6).
"""
from ..db import lire_tout, lire_un, lire_valeur, executer, transaction
from ..fichiers import chemin_relatif, ranger, taille_ko


# ------------------------------------------------------------------ lecture (Q2)
def notice(id_production):
    return lire_un("""
        SELECT p.*, t.code_type, t.libelle_type, d.nom_domaine,
               dp.nom_domaine AS grand_domaine,
               e.nom_etablissement, e.sigle AS sigle_etablissement, e.ville, pa.nom_pays,
               pr.nom_projet, pr.description AS description_projet,
               CONCAT(en.titre, ' ', en.prenom, ' ', en.nom) AS validateur,
               vc.id_version AS id_version_courante, vc.numero_version AS version_courante,
               vc.chemin_pdf, vc.date_depot AS date_version_courante,
               vis.nb_consultations, vis.nb_telechargements, vis.nb_partages, vis.nb_citations
          FROM production p
          JOIN type_production t           ON t.id_type = p.id_type
          JOIN domaine_etude d             ON d.id_domaine = p.id_domaine
          LEFT JOIN domaine_etude dp       ON dp.id_domaine = d.id_domaine_parent
          JOIN etablissement e             ON e.id_etablissement = p.id_etablissement
          JOIN pays pa                     ON pa.id_pays = e.id_pays
          LEFT JOIN projet_collectif pr    ON pr.id_projet = p.id_projet
          LEFT JOIN encadreur en           ON en.id_encadreur = p.id_validateur
          LEFT JOIN v_version_courante vc  ON vc.id_production = p.id_production
          JOIN v_visibilite_production vis ON vis.id_production = p.id_production
         WHERE p.id_production = %s""", (id_production,))


def versions(id_production):
    return lire_tout("""
        SELECT v.id_version, v.numero_version, v.chemin_pdf, v.taille_ko, v.note_modification,
               v.date_depot, v.est_courante, CONCAT(e.prenom, ' ', e.nom) AS deposant,
               (SELECT COUNT(*) FROM interaction i
                 WHERE i.id_version = v.id_version AND i.type_interaction = 'telechargement') AS nb_telechargements
          FROM version_production v
          JOIN etudiant e ON e.id_etudiant = v.id_deposant
         WHERE v.id_production = %s
         ORDER BY v.date_depot DESC""", (id_production,))


def auteurs(id_production):
    return lire_tout("""
        SELECT c.ordre_auteur, c.role_auteur, e.id_etudiant, e.prenom, e.nom,
               f.sigle_filiere, et.sigle AS sigle_etablissement
          FROM collaboration c
          JOIN etudiant e       ON e.id_etudiant = c.id_etudiant
          JOIN filiere f        ON f.id_filiere = e.id_filiere
          JOIN departement dp   ON dp.id_departement = f.id_departement
          JOIN etablissement et ON et.id_etablissement = dp.id_etablissement
         WHERE c.id_production = %s
         ORDER BY c.ordre_auteur""", (id_production,))


def encadrants(id_production):
    return lire_tout("""
        SELECT en.id_encadreur, en.titre, en.prenom, en.nom, en.fonction, enc.role_encadrant,
               COALESCE(et.sigle, en.organisme_externe) AS rattachement
          FROM encadrement enc
          JOIN encadreur en          ON en.id_encadreur = enc.id_encadreur
          LEFT JOIN etablissement et ON et.id_etablissement = en.id_etablissement
         WHERE enc.id_production = %s
         ORDER BY FIELD(enc.role_encadrant, 'directeur', 'co_encadrant', 'maitre_stage', 'rapporteur')""",
                     (id_production,))


def ressources(id_production):
    return lire_tout("SELECT * FROM ressource WHERE id_production = %s ORDER BY type_ressource",
                     (id_production,))


def mots_cles(id_production):
    return [r["libelle"] for r in lire_tout("""
        SELECT m.libelle FROM production_mot_cle pm JOIN mot_cle m ON m.id_mot_cle = pm.id_mot_cle
         WHERE pm.id_production = %s ORDER BY m.libelle""", (id_production,))]


def pays_couverts(id_production):
    return lire_tout("""
        SELECT pa.code_iso, pa.nom_pays FROM couverture_geographique cg
          JOIN pays pa ON pa.id_pays = cg.id_pays
         WHERE cg.id_production = %s ORDER BY pa.nom_pays""", (id_production,))


def citations_recues(id_production):
    return lire_tout("""
        SELECT ci.date_citation, ci.reference_externe, pc.id_production AS id_citante,
               pc.code_production AS code_citante, pc.titre AS titre_citante
          FROM citation ci
          LEFT JOIN production pc ON pc.id_production = ci.id_production_citante
         WHERE ci.id_production_citee = %s
         ORDER BY ci.date_citation DESC""", (id_production,))


def version(id_production, id_version):
    return lire_un("SELECT * FROM version_production WHERE id_production = %s AND id_version = %s",
                   (id_production, id_version))


# ------------------------------------------------------------------ journal de visibilité (Q6.3 à Q6.5)
def enregistrer_interaction(id_production, type_interaction, id_version=None, canal=None, pays=None, id_compte=None):
    """Incrémente un compteur en ajoutant un événement au journal (id_compte vide pour un visiteur)."""
    executer("""INSERT INTO interaction (type_interaction, canal_partage, code_pays_visiteur, id_production,
                                         id_version, id_compte)
                VALUES (%s, %s, %s, %s, %s, %s)""", (type_interaction, canal, pays, id_production, id_version, id_compte))


# ------------------------------------------------------------------ dépôt d'une production
def prochain_code(cur, annee):
    """Code pérenne SV-AAAA-NNNN : numéro d'ordre dans l'année de publication."""
    cur.execute("""SELECT COALESCE(MAX(CAST(SUBSTRING(code_production, 9) AS UNSIGNED)), 0) + 1 AS n
                     FROM production WHERE code_production LIKE %s FOR UPDATE""", (f"SV-{annee}-%",))
    return f"SV-{annee}-{int(cur.fetchone()['n']):04d}"


def deposer(d):
    """Enregistre une nouvelle production et sa version v1.0 en une seule transaction.

    d : dictionnaire déjà contrôlé par le formulaire (voir routes/depot.py).
    Renvoie (id_production, code_production).
    """
    with transaction() as cur:
        # L'établissement de la production est celui de l'auteur principal.
        cur.execute("""SELECT dp.id_etablissement FROM etudiant e
                         JOIN filiere f      ON f.id_filiere = e.id_filiere
                         JOIN departement dp ON dp.id_departement = f.id_departement
                        WHERE e.id_etudiant = %s""", (d["id_auteur"],))
        etudiant = cur.fetchone()
        code = prochain_code(cur, d["date_publication"][:4])
        cur.execute("""
            INSERT INTO production (code_production, titre, resume, date_publication, langue, licence,
                                    niveau_acces, statut_validation, id_type, id_domaine, id_etablissement, id_projet)
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, NULL)""",
                    (code, d["titre"], d["resume"], d["date_publication"], d["langue"], d["licence"], d["niveau_acces"],
                     d["statut"], d["id_type"], d["id_domaine"], etudiant["id_etablissement"]))
        id_production = cur.lastrowid

        # Collaboration : l'auteur principal en premier, puis les coauteurs.
        cur.execute("INSERT INTO collaboration (id_production, id_etudiant, role_auteur, ordre_auteur) "
                    "VALUES (%s, %s, 'auteur_principal', 1)", (id_production, d["id_auteur"]))
        for ordre, id_coauteur in enumerate(d["coauteurs"], start=2):
            cur.execute("INSERT INTO collaboration (id_production, id_etudiant, role_auteur, ordre_auteur) "
                        "VALUES (%s, %s, 'coauteur', %s)", (id_production, id_coauteur, ordre))

        # Mots-clés : le vocabulaire n'est jamais dupliqué (libellé unique).
        for libelle in d["mots_cles"]:
            cur.execute("INSERT IGNORE INTO mot_cle (libelle) VALUES (%s)", (libelle,))
            cur.execute("INSERT IGNORE INTO production_mot_cle (id_production, id_mot_cle) "
                        "SELECT %s, id_mot_cle FROM mot_cle WHERE libelle = %s", (id_production, libelle))

        for id_pays in d["pays"]:
            cur.execute("INSERT INTO couverture_geographique (id_production, id_pays) VALUES (%s, %s)",
                        (id_production, id_pays))

        _inserer_version(cur, id_production, code, "v1.0", d["note"], d["id_auteur"], d["pdf"], d["url_pdf"])

        for r in d["ressources"]:
            cur.execute("INSERT INTO ressource (id_production, type_ressource, libelle, url) "
                        "VALUES (%s, %s, %s, %s)", (id_production, r["type"], r["libelle"], r["url"]))
    return id_production, code


def _inserer_version(cur, id_production, code, numero, note, id_deposant, pdf, url_pdf):
    """Ajoute une version courante ; pdf (octets) est rangé dans la base, sinon url_pdf est gardée."""
    cur.execute("""
        INSERT INTO version_production (id_production, numero_version, chemin_pdf, taille_ko,
                                        note_modification, est_courante, id_deposant)
        VALUES (%s, %s, %s, %s, %s, 1, %s)""",
                (id_production, numero, chemin_relatif(code, numero) if pdf else url_pdf,
                 taille_ko(pdf) if pdf else None, note, id_deposant))
    if pdf:
        ranger(cur, cur.lastrowid, pdf)


# ------------------------------------------------------------------ modification de la notice (RG-28, RG-29)
def modifier(id_production, niveau_acces, titre=None, resume=None, statut_demande="soumise"):
    """Titre et résumé ne changent que tant que la production n'est pas vérifiée. Elle est
    alors en ligne sans vérification (« publiee ») ou repart en vérification (« soumise »)."""
    if titre is None:
        executer("UPDATE production SET niveau_acces = %s WHERE id_production = %s", (niveau_acces, id_production))
    else:
        executer("""UPDATE production
                       SET niveau_acces = %s, titre = %s, resume = %s,
                           statut_validation = %s, id_validateur = NULL, date_validation = NULL
                     WHERE id_production = %s AND statut_validation <> 'validee'""",
                 (niveau_acces, titre, resume, statut_demande, id_production))


# ------------------------------------------------------------------ nouvelle version (Q6.2)
def numeros_suivants(numero):
    """Pour 'v1.1' : ('v1.2', 'v2.0') = (modification mineure, majeure)."""
    majeur, mineur = numero.lstrip("v").split(".")
    return f"v{majeur}.{int(mineur) + 1}", f"v{int(majeur) + 1}.0"


def ajouter_version(id_production, code, numero, note, id_deposant, pdf, url_pdf):
    """Bascule est_courante : l'ancienne version cesse d'être courante, la
    nouvelle le devient, dans une même transaction (tout ou rien)."""
    with transaction() as cur:
        cur.execute("UPDATE version_production SET est_courante = 0 "
                    "WHERE id_production = %s AND est_courante = 1", (id_production,))
        _inserer_version(cur, id_production, code, numero, note, id_deposant, pdf, url_pdf)


# ------------------------------------------------------------------ validation académique (Q6.1)
def decider(id_production, decision, id_encadreur, commentaire):
    """Applique la décision ; le déclencheur RG-14 contrôle le validateur.

    L'administrateur qui décide d'un travail non confié en devient le rapporteur : la
    décision garde ainsi son auteur, et le travail ne peut plus la contourner (RG-30)."""
    with transaction() as cur:
        if decision == "en_revision":
            cur.execute("""UPDATE production SET statut_validation = 'en_revision', commentaire_validation = %s
                            WHERE id_production = %s""", (commentaire or None, id_production))
        else:
            cur.execute("""UPDATE production
                              SET statut_validation = %s, id_validateur = %s, date_validation = NOW(),
                                  commentaire_validation = %s
                            WHERE id_production = %s""", (decision, id_encadreur, commentaire or None, id_production))
        cur.execute("SELECT COUNT(*) AS n FROM encadrement WHERE id_production = %s", (id_production,))
        if cur.fetchone()["n"] == 0:
            cur.execute("""INSERT INTO encadrement (id_production, id_encadreur, role_encadrant)
                           VALUES (%s, %s, 'rapporteur')""", (id_production, id_encadreur))


def statut(id_production):
    return lire_valeur("SELECT statut_validation FROM production WHERE id_production = %s", (id_production,))
