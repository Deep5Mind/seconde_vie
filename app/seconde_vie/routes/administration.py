"""Actions des propriétaires de la plateforme : ajouter un encadreur, lui confier un travail."""
import pymysql
from flask import Blueprint, abort, flash, redirect, request, session, url_for

from ..acces import administrateur_requis, jeton_activation
from ..db import message_erreur_base
from ..libelles import TITRES
from ..requetes import comptes, productions
from .compte import EMAIL

bp = Blueprint("administration", __name__, url_prefix="/administration")


def _montrer_lien(compte):
    """Le lien s'affiche une fois dans l'espace administrateur, qui l'envoie lui-même."""
    session["activation"] = {"nom": f"{compte['prenom']} {compte['nom']}",
                             "lien": url_for("compte.activer", jeton=jeton_activation(compte), _external=True)}


@bp.route("/encadreur", methods=["POST"])
@administrateur_requis
def ajouter_encadreur():
    f = request.form
    d = {"titre": f.get("titre", ""), "prenom": f.get("prenom", "").strip()[:80],
         "nom": f.get("nom", "").strip().upper()[:80], "email": f.get("email", "").strip().lower()[:150],
         "fonction": f.get("fonction", "").strip()[:100], "organisme": f.get("organisme", "").strip()[:150]}
    if not all(d.values()) or d["titre"] not in TITRES:
        flash("Remplissez toutes les informations sur l'encadreur.", "danger")
    elif not EMAIL.fullmatch(d["email"]):
        flash("L'adresse électronique est invalide.", "danger")
    elif comptes.email_utilise(d["email"]):
        flash("Un compte existe déjà avec cette adresse.", "danger")
    else:
        try:
            _montrer_lien(comptes.par_id(comptes.ajouter_encadreur(d)))
        except pymysql.MySQLError as exc:
            flash(message_erreur_base(exc), "danger")
    return redirect(url_for("compte.espace") + "#encadreurs")


@bp.route("/encadreur/<int:id_encadreur>/lien", methods=["POST"])
@administrateur_requis
def nouveau_lien(id_encadreur):
    """Premier mot de passe, ou mot de passe oublié. Un administrateur n'est pas concerné."""
    compte = comptes.par_encadreur(id_encadreur)
    if compte is None or compte["est_admin"]:
        abort(404)
    _montrer_lien(compte)
    return redirect(url_for("compte.espace") + "#encadreurs")


@bp.route("/production/<int:id_production>/confier", methods=["POST"])
@administrateur_requis
def confier(id_production):
    id_encadreur = request.form.get("id_encadreur", type=int)
    if productions.statut(id_production) not in ("soumise", "en_revision"):
        flash("Cette production n'est pas à vérifier.", "warning")
    elif not id_encadreur:
        flash("Choisissez un encadreur.", "danger")
    else:
        try:
            comptes.confier(id_production, id_encadreur)
            flash("Travail confié. L'encadreur le voit dans son espace.", "success")
        except pymysql.MySQLError as exc:
            flash(message_erreur_base(exc), "danger")
    return redirect(url_for("compte.espace") + "#confier")
