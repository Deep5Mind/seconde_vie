"""Comptes de connexion, espace personnel et messages (tables compte et message)."""
from werkzeug.security import generate_password_hash

from ..db import executer, lire_tout, lire_un, lire_valeur, transaction

# Département des formations ajoutées par les étudiants, qui n'indiquent pas le leur.
DEPARTEMENT_COMMUN = "Formations"

# L'adresse de connexion est l'email de l'étudiant ou de l'encadreur : elle
# n'est pas recopiée dans la table compte (3FN).
_COMPTE = """
    SELECT c.id_compte, c.empreinte_mdp, c.est_admin, c.id_etudiant, c.id_encadreur,
           COALESCE(e.prenom, en.prenom) AS prenom, COALESCE(e.nom, en.nom) AS nom,
           COALESCE(e.email, en.email)   AS email,
           (SELECT COUNT(*) FROM message m
              JOIN collaboration co ON co.id_production = m.id_production
             WHERE co.id_etudiant = c.id_etudiant AND m.est_lu = 0) AS messages_non_lus
      FROM compte c
      LEFT JOIN etudiant e   ON e.id_etudiant = c.id_etudiant
      LEFT JOIN encadreur en ON en.id_encadreur = c.id_encadreur """


def par_id(id_compte):
    return lire_un(_COMPTE + "WHERE c.id_compte = %s", (id_compte,))


def par_email(email):
    return lire_un(_COMPTE + "WHERE COALESCE(e.email, en.email) = %s", (email,))


def email_utilise(email):
    return bool(lire_valeur("""SELECT (SELECT COUNT(*) FROM etudiant WHERE email = %s)
                                    + (SELECT COUNT(*) FROM encadreur WHERE email = %s) AS n""", (email, email)))


def inscrire(d):
    """Crée l'étudiant et son compte dans une même transaction ; renvoie id_compte."""
    with transaction() as cur:
        if d.get("nouvelle_formation"):
            d["id_filiere"] = _formation(cur, d["nouvelle_formation"])
        cur.execute("""INSERT INTO etudiant (nom, prenom, email, annee_entree, id_filiere, id_niveau)
                       VALUES (%s, %s, %s, %s, %s, %s)""",
                    (d["nom"], d["prenom"], d["email"], d["annee_entree"], d["id_filiere"], d["id_niveau"]))
        cur.execute("INSERT INTO compte (empreinte_mdp, id_etudiant) VALUES (%s, %s)",
                    (generate_password_hash(d["mot_de_passe"]), cur.lastrowid))
        return cur.lastrowid


def _formation(cur, n):
    """Formation saisie par l'étudiant : l'école et la formation sont réutilisées si
    elles existent déjà, sinon elles sont ajoutées. La comparaison ignore les
    majuscules et les accents (collation utf8mb4_unicode_ci)."""
    cur.execute("""SELECT id_etablissement FROM etablissement
                    WHERE id_pays = %s AND (nom_etablissement = %s OR sigle = %s)
                    ORDER BY nom_etablissement = %s DESC LIMIT 1""", (n["id_pays"], n["ecole"], n["sigle"], n["ecole"]))
    ligne = cur.fetchone()
    if ligne:
        id_etablissement = ligne["id_etablissement"]
    else:
        cur.execute("""INSERT INTO etablissement (nom_etablissement, sigle, type_etablissement, ville, id_pays)
                       VALUES (%s, %s, %s, %s, %s)""", (n["ecole"], n["sigle"], n["type"], n["ville"], n["id_pays"]))
        id_etablissement = cur.lastrowid
    cur.execute("""SELECT f.id_filiere FROM filiere f JOIN departement d ON d.id_departement = f.id_departement
                    WHERE d.id_etablissement = %s AND f.nom_filiere = %s LIMIT 1""", (id_etablissement, n["formation"]))
    ligne = cur.fetchone()
    if ligne:
        return ligne["id_filiere"]
    cur.execute("SELECT id_departement FROM departement WHERE id_etablissement = %s AND nom_departement = %s",
                (id_etablissement, DEPARTEMENT_COMMUN))
    ligne = cur.fetchone()
    if ligne:
        id_departement = ligne["id_departement"]
    else:
        cur.execute("INSERT INTO departement (nom_departement, id_etablissement) VALUES (%s, %s)",
                    (DEPARTEMENT_COMMUN, id_etablissement))
        id_departement = cur.lastrowid
    cur.execute("INSERT INTO filiere (nom_filiere, diplome_vise, id_departement) VALUES (%s, %s, %s)",
                (n["formation"], n["diplome"], id_departement))
    return cur.lastrowid


# ------------------------------------------------------------------ encadreurs, ajoutés par l'administrateur
def ajouter_encadreur(d):
    """Crée l'encadreur et son compte, sans mot de passe ; renvoie id_compte."""
    with transaction() as cur:
        cur.execute("""INSERT INTO encadreur (titre, nom, prenom, email, fonction, organisme_externe)
                       VALUES (%s, %s, %s, %s, %s, %s)""",
                    (d["titre"], d["nom"], d["prenom"], d["email"], d["fonction"], d["organisme"]))
        cur.execute("INSERT INTO compte (id_encadreur) VALUES (%s)", (cur.lastrowid,))
        return cur.lastrowid


def par_encadreur(id_encadreur):
    return lire_un(_COMPTE + "WHERE c.id_encadreur = %s", (id_encadreur,))


def choisir_mot_de_passe(id_compte, mot_de_passe):
    executer("UPDATE compte SET empreinte_mdp = %s WHERE id_compte = %s",
             (generate_password_hash(mot_de_passe), id_compte))


def encadreurs_et_charge():
    """Encadreurs, état de leur compte et nombre de travaux qui attendent leur avis."""
    return lire_tout("""
        SELECT en.id_encadreur, en.titre, en.prenom, en.nom, en.email, en.fonction,
               COALESCE(et.sigle, en.organisme_externe) AS rattachement,
               c.empreinte_mdp IS NOT NULL AS est_actif, COALESCE(c.est_admin, 0) AS est_admin,
               (SELECT COUNT(*) FROM encadrement x JOIN production p ON p.id_production = x.id_production
                 WHERE x.id_encadreur = en.id_encadreur
                   AND p.statut_validation IN ('soumise', 'en_revision')) AS en_attente
          FROM encadreur en
          LEFT JOIN compte c         ON c.id_encadreur = en.id_encadreur
          LEFT JOIN etablissement et ON et.id_etablissement = en.id_etablissement
         ORDER BY est_actif DESC, en.nom, en.prenom""")


def a_confier():
    """Travaux à vérifier, avec les encadreurs auxquels ils sont déjà confiés."""
    return lire_tout("""
        SELECT p.id_production, p.code_production, p.titre, p.statut_validation, p.date_creation,
               t.libelle_type, d.nom_domaine,
               (SELECT GROUP_CONCAT(CONCAT(en.titre, ' ', en.prenom, ' ', en.nom) SEPARATOR ', ')
                  FROM encadrement x JOIN encadreur en ON en.id_encadreur = x.id_encadreur
                 WHERE x.id_production = p.id_production) AS confie_a
          FROM production p
          JOIN type_production t ON t.id_type = p.id_type
          JOIN domaine_etude d   ON d.id_domaine = p.id_domaine
         WHERE p.statut_validation IN ('soumise', 'en_revision')
         ORDER BY confie_a IS NOT NULL, p.date_creation""")


def confier(id_production, id_encadreur):
    """Confie le travail à un encadreur, au rôle de rapporteur ; un second envoi remplace le premier."""
    with transaction() as cur:
        cur.execute("SELECT id_encadreur, role_encadrant FROM encadrement WHERE id_production = %s FOR UPDATE",
                    (id_production,))
        lignes = cur.fetchall()
        if any(l["id_encadreur"] == id_encadreur for l in lignes):
            return
        if any(l["role_encadrant"] == "rapporteur" for l in lignes):
            cur.execute("""UPDATE encadrement SET id_encadreur = %s
                            WHERE id_production = %s AND role_encadrant = 'rapporteur'""", (id_encadreur, id_production))
        else:
            cur.execute("""INSERT INTO encadrement (id_production, id_encadreur, role_encadrant)
                           VALUES (%s, %s, 'rapporteur')""", (id_production, id_encadreur))


def definir_mots_de_passe(mot_de_passe, tous=False):
    """Commande mdp-demo : active les comptes du jeu d'essai. Renvoie leur nombre."""
    lignes = lire_tout("SELECT id_compte FROM compte" + ("" if tous else " WHERE empreinte_mdp IS NULL"))
    with transaction() as cur:
        for l in lignes:
            cur.execute("UPDATE compte SET empreinte_mdp = %s WHERE id_compte = %s",
                        (generate_password_hash(mot_de_passe), l["id_compte"]))
    return len(lignes)


# ------------------------------------------------------------------ liens entre une personne et une production
def est_auteur(id_production, id_etudiant):
    return bool(lire_valeur("SELECT COUNT(*) AS n FROM collaboration WHERE id_production = %s AND id_etudiant = %s",
                            (id_production, id_etudiant)))


def encadreurs_de(id_production):
    return {l["id_encadreur"] for l in
            lire_tout("SELECT id_encadreur FROM encadrement WHERE id_production = %s", (id_production,))}


# ------------------------------------------------------------------ espace personnel
def a_valider(id_encadreur, est_admin):
    """Productions confiées à cet encadreur ; l'administrateur voit en plus
    celles qui n'ont encore aucun encadreur (RG-14)."""
    return lire_tout("""
        SELECT p.id_production, p.code_production, p.titre, p.statut_validation, p.date_creation,
               e.sigle AS sigle_etablissement, t.libelle_type, enc.role_encadrant
          FROM production p
          JOIN etablissement e      ON e.id_etablissement = p.id_etablissement
          JOIN type_production t    ON t.id_type = p.id_type
          LEFT JOIN encadrement enc ON enc.id_production = p.id_production AND enc.id_encadreur = %s
         WHERE p.statut_validation IN ('soumise', 'en_revision')
           AND (enc.id_encadreur IS NOT NULL
                OR (%s = 1 AND NOT EXISTS (SELECT 1 FROM encadrement x WHERE x.id_production = p.id_production)))
         ORDER BY p.date_creation""", (id_encadreur, 1 if est_admin else 0))


def productions_encadrees(id_encadreur):
    return lire_tout("""
        SELECT p.id_production, p.code_production, p.titre, p.statut_validation, p.niveau_acces, enc.role_encadrant
          FROM encadrement enc JOIN production p ON p.id_production = enc.id_production
         WHERE enc.id_encadreur = %s
         ORDER BY p.date_publication DESC""", (id_encadreur,))


# ------------------------------------------------------------------ messages aux auteurs
def envoyer_message(id_production, contenu, id_compte=None, nom=None, email=None):
    executer("""INSERT INTO message (contenu, nom_expediteur, email_expediteur, id_production, id_compte)
                VALUES (%s, %s, %s, %s, %s)""",
             (contenu, None if id_compte else nom, None if id_compte else email, id_production, id_compte))


def messages_recus(id_etudiant):
    """Messages reçus par un étudiant sur les productions dont il est auteur."""
    return lire_tout("""
        SELECT m.id_message, m.contenu, m.date_envoi, m.est_lu, p.id_production, p.code_production, p.titre,
               COALESCE(m.nom_expediteur, CONCAT(e.prenom, ' ', e.nom),
                        CONCAT(en.titre, ' ', en.prenom, ' ', en.nom)) AS expediteur,
               COALESCE(m.email_expediteur, e.email, en.email)         AS email
          FROM message m
          JOIN collaboration co  ON co.id_production = m.id_production AND co.id_etudiant = %s
          JOIN production p      ON p.id_production = m.id_production
          LEFT JOIN compte c     ON c.id_compte = m.id_compte
          LEFT JOIN etudiant e   ON e.id_etudiant = c.id_etudiant
          LEFT JOIN encadreur en ON en.id_encadreur = c.id_encadreur
         ORDER BY m.date_envoi DESC""", (id_etudiant,))


def marquer_lus(id_etudiant):
    executer("""UPDATE message m JOIN collaboration co ON co.id_production = m.id_production
                   SET m.est_lu = 1
                 WHERE co.id_etudiant = %s AND m.est_lu = 0""", (id_etudiant,))
