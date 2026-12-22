"""Connexion, inscription, espace personnel, validation et messages aux auteurs."""
import datetime as dt
import re

import pymysql
from flask import Blueprint, abort, flash, g, redirect, render_template, request, session, url_for
from werkzeug.security import check_password_hash

from ..acces import connexion_requise, ouvrir_session, peut_decider, peut_modifier
from ..db import message_erreur_base
from ..requetes import comptes, etudiants, productions, referentiels

bp = Blueprint("compte", __name__)

DECISIONS = {"validee": "validée", "en_revision": "renvoyée en révision", "rejetee": "rejetée"}
EMAIL = re.compile(r"[^@\s]+@[^@\s]+\.[^@\s]{2,}")


def _suivant():
    """Page demandée avant la connexion ; seules les adresses internes sont acceptées."""
    s = request.values.get("suivant", "")
    return s if s.startswith("/") and not s.startswith("//") and "\\" not in s else url_for("compte.espace")


# ------------------------------------------------------------------ connexion
@bp.route("/connexion", methods=["GET", "POST"])
def connexion():
    if g.compte:
        return redirect(url_for("compte.espace"))
    if request.method == "POST":
        compte = comptes.par_email(request.form.get("email", "").strip())
        if compte and compte["empreinte_mdp"] and \
                check_password_hash(compte["empreinte_mdp"], request.form.get("mot_de_passe", "")):
            ouvrir_session(compte["id_compte"])
            flash(f"Bonjour {compte['prenom']}.", "success")
            return redirect(_suivant())
        # Même message dans tous les cas : on ne dit pas si l'adresse existe.
        flash("Adresse ou mot de passe incorrect.", "danger")
        return render_template("compte/connexion.html", suivant=request.form.get("suivant", "")), 401
    return render_template("compte/connexion.html", suivant=request.args.get("suivant", ""))


@bp.route("/deconnexion", methods=["POST"])
def deconnexion():
    session.clear()
    flash("Vous êtes déconnecté.", "info")
    return redirect(url_for("catalogue.accueil"))


@bp.route("/inscription", methods=["GET", "POST"])
def inscription():
    """Un étudiant crée son compte lui-même ; un encadreur est créé par
    l'administrateur, car il a le pouvoir de valider."""
    if g.compte:
        return redirect(url_for("compte.espace"))
    f, erreurs = request.form, []
    if request.method == "POST":
        d = {"prenom": f.get("prenom", "").strip()[:80], "nom": f.get("nom", "").strip().upper()[:80],
             "email": f.get("email", "").strip().lower()[:150],
             "id_filiere": f.get("id_filiere", type=int), "id_niveau": f.get("id_niveau", type=int),
             "annee_entree": f.get("annee_entree", type=int), "mot_de_passe": f.get("mot_de_passe", "")}
        if not d["prenom"] or not d["nom"]:
            erreurs.append("Le prénom et le nom sont obligatoires.")
        if not EMAIL.fullmatch(d["email"]):
            erreurs.append("L'adresse électronique est invalide.")
        elif comptes.email_utilise(d["email"]):
            erreurs.append("Un compte existe déjà avec cette adresse.")
        if not d["id_filiere"] or not d["id_niveau"]:
            erreurs.append("Choisissez votre formation et votre niveau.")
        if not d["annee_entree"] or not 1990 <= d["annee_entree"] <= dt.date.today().year:
            erreurs.append("L'année d'entrée est invalide.")
        if len(d["mot_de_passe"]) < 8:
            erreurs.append("Le mot de passe doit compter au moins 8 caractères.")
        elif d["mot_de_passe"] != f.get("confirmation", ""):
            erreurs.append("Les deux mots de passe sont différents.")
        if not erreurs:
            try:
                ouvrir_session(comptes.inscrire(d))
                flash("Compte créé. Vous pouvez déposer votre premier travail.", "success")
                return redirect(url_for("compte.espace"))
            except pymysql.MySQLError as exc:
                erreurs.append(message_erreur_base(exc))
        for e in erreurs:
            flash(e, "danger")
    return render_template("compte/inscription.html", s=f, filieres=referentiels.filieres(),
                           niveaux=referentiels.niveaux(), annee=dt.date.today().year), 400 if erreurs else 200


# ------------------------------------------------------------------ espace personnel
@bp.route("/mon-espace")
@connexion_requise()
def espace():
    c = g.compte
    if c["id_etudiant"]:
        messages = comptes.messages_recus(c["id_etudiant"])
        comptes.marquer_lus(c["id_etudiant"])       # affichés une fois comme « nouveaux »
        return render_template("compte/espace_etudiant.html", messages=messages,
                               productions=etudiants.productions(c["id_etudiant"]))
    return render_template("compte/espace_encadreur.html",
                           attente=comptes.a_valider(c["id_encadreur"], c["est_admin"]),
                           encadrees=comptes.productions_encadrees(c["id_encadreur"]))


@bp.route("/production/<int:id_production>/decision", methods=["POST"])
@connexion_requise("encadreur")
def decision(id_production):
    """Décision de l'encadreur connecté. La base contrôle une seconde fois le
    validateur (déclencheur RG-14)."""
    choix = request.form.get("decision")
    commentaire = request.form.get("commentaire", "").strip()[:500]
    if productions.statut(id_production) not in ("soumise", "en_revision"):
        flash("Cette production n'attend pas de décision.", "warning")
    elif not peut_decider(id_production):
        flash("Vous n'encadrez pas cette production (RG-14).", "danger")
    elif choix not in DECISIONS:
        flash("Décision inconnue.", "danger")
    elif choix == "rejetee" and not commentaire:
        flash("Un rejet doit être motivé par un commentaire (RG-15).", "danger")
    else:
        try:
            productions.decider(id_production, choix, g.compte["id_encadreur"], commentaire)
            flash(f"Production {DECISIONS[choix]}.", "success")
        except pymysql.MySQLError as exc:
            flash(message_erreur_base(exc), "danger")
    return redirect(url_for("compte.espace"))


# ------------------------------------------------------------------ message aux auteurs
@bp.route("/production/<int:id_production>/message", methods=["POST"])
def message(id_production):
    """RG-27 : on peut écrire aux auteurs de toute production validée, même
    si sa lecture est restreinte."""
    if productions.statut(id_production) != "validee" or peut_modifier(id_production):
        abort(404)
    contenu = request.form.get("contenu", "").strip()
    nom = request.form.get("nom", "").strip()[:120]
    email = request.form.get("email", "").strip()[:150]
    if not 20 <= len(contenu) <= 2000:
        flash("Le message doit compter entre 20 et 2 000 caractères.", "danger")
    elif not g.compte and (not nom or not EMAIL.fullmatch(email)):
        flash("Indiquez votre nom et une adresse valide pour recevoir une réponse.", "danger")
    else:
        comptes.envoyer_message(id_production, contenu, g.compte["id_compte"] if g.compte else None, nom, email)
        flash("Message envoyé. Les auteurs le liront dans leur espace.", "success")
    return redirect(url_for("catalogue.detail", id_production=id_production))
