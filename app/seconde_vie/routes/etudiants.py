"""Annuaire et portfolio des étudiants."""
from flask import Blueprint, abort, g, render_template

from ..requetes import etudiants

bp = Blueprint("etudiants", __name__)


@bp.route("/etudiants")
def liste():
    return render_template("etudiant/liste.html", etudiants=etudiants.liste())


@bp.route("/etudiant/<int:id_etudiant>")
def portfolio(id_etudiant):
    profil = etudiants.profil(id_etudiant)
    if profil is None:
        abort(404)
    # Le portfolio public ne montre que les productions validées ; l'étudiant
    # connecté (et l'administrateur) voit aussi les autres.
    productions = etudiants.productions(id_etudiant)
    if not (g.compte and (g.compte["id_etudiant"] == id_etudiant or g.compte["est_admin"])):
        productions = [p for p in productions if p["statut_validation"] == "validee"]
    return render_template(
        "etudiant/portfolio.html", e=profil,
        competences=etudiants.competences(id_etudiant),
        liens=etudiants.liens(id_etudiant),
        productions=productions,
        synthese=etudiants.synthese(id_etudiant),
    )
