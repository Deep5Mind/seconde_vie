"""Connexion, droits d'accès et protection des formulaires.

La personne connectée est disponible partout dans g.compte (None pour un
visiteur). Les règles de lecture et de modification sont réunies ici :
aucune page ne décide seule de ce qu'elle montre.
"""
import functools
import hmac
import secrets

from flask import abort, flash, g, redirect, request, session, url_for

from .requetes import comptes


# ------------------------------------------------------------------ session
def charger_compte():
    """Avant chaque page : retrouve la personne connectée."""
    g.compte = None
    if request.endpoint == "static":
        return
    id_compte = session.get("id_compte")
    if id_compte:
        g.compte = comptes.par_id(id_compte)
        if g.compte is None:            # compte supprimé entre-temps
            session.pop("id_compte", None)


def ouvrir_session(id_compte):
    vues = session.get("vues", [])
    session.clear()                     # nouveau jeton à chaque connexion
    session["id_compte"] = id_compte
    session["vues"] = vues


def jeton():
    """Jeton secret placé dans chaque formulaire : il prouve que l'envoi vient
    bien d'une page de Seconde Vie (protection contre les faux formulaires)."""
    if "jeton" not in session:
        session["jeton"] = secrets.token_hex(16)
    return session["jeton"]


def verifier_jeton():
    if request.method == "POST":
        attendu, recu = session.get("jeton", ""), request.form.get("jeton", "")
        if not attendu or not hmac.compare_digest(attendu.encode(), recu.encode()):
            abort(400)


def connexion_requise(role=None):
    """Réserve une page aux personnes connectées, ou à un rôle précis
    ('etudiant' ou 'encadreur')."""
    def decorateur(vue):
        @functools.wraps(vue)
        def enveloppe(*args, **kwargs):
            if g.compte is None:
                flash("Connectez-vous pour accéder à cette page.", "info")
                suivant = request.path if request.method == "GET" else None
                return redirect(url_for("compte.connexion", suivant=suivant))
            if role and not g.compte[f"id_{role}"]:
                flash("Cette page est réservée aux étudiants." if role == "etudiant"
                      else "Cette page est réservée aux encadreurs.", "warning")
                return redirect(url_for("compte.espace"))
            return vue(*args, **kwargs)
        return enveloppe
    return decorateur


# ------------------------------------------------------------------ droits sur une production
def peut_modifier(id_production):
    """RG-28 : seuls les auteurs modifient une production ou ajoutent une version."""
    return bool(g.compte and g.compte["id_etudiant"]
                and comptes.est_auteur(id_production, g.compte["id_etudiant"]))


def peut_decider(id_production):
    """RG-14 : un encadreur de la production ou, si elle n'en a aucun, l'administrateur."""
    if not g.compte or not g.compte["id_encadreur"]:
        return False
    encadreurs = comptes.encadreurs_de(id_production)
    return g.compte["id_encadreur"] in encadreurs or (not encadreurs and bool(g.compte["est_admin"]))


def peut_voir(p):
    """RG-26 : p est la notice de la production (statut et niveau d'accès)."""
    validee = p["statut_validation"] == "validee"
    if validee and p["niveau_acces"] == "public":
        return True
    if g.compte is None:
        return False
    if validee and p["niveau_acces"] == "interne":
        return True
    return bool(g.compte["est_admin"]) or peut_modifier(p["id_production"]) \
        or g.compte["id_encadreur"] in comptes.encadreurs_de(p["id_production"])
