"""Comptes de connexion, espace personnel et messages (tables compte et message)."""
from werkzeug.security import generate_password_hash

from ..db import executer, lire_tout, lire_un, lire_valeur, transaction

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
        cur.execute("""INSERT INTO etudiant (nom, prenom, email, annee_entree, id_filiere, id_niveau)
                       VALUES (%s, %s, %s, %s, %s, %s)""",
                    (d["nom"], d["prenom"], d["email"], d["annee_entree"], d["id_filiere"], d["id_niveau"]))
        cur.execute("INSERT INTO compte (empreinte_mdp, id_etudiant) VALUES (%s, %s)",
                    (generate_password_hash(d["mot_de_passe"]), cur.lastrowid))
        return cur.lastrowid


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
    """Productions que cet encadreur peut valider ; l'administrateur voit en plus
    les projets personnels, qui n'ont aucun encadreur (RG-14)."""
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
