"""Mini tableau de bord et file de validation académique."""
import pymysql
from flask import Blueprint, flash, redirect, render_template, request, url_for

from ..db import message_erreur_base
from ..requetes import productions, statistiques

bp = Blueprint("tableau_bord", __name__)

DECISIONS = {"validee": "validée", "en_revision": "renvoyée en révision", "rejetee": "rejetée"}


@bp.route("/tableau-de-bord")
def tableau_bord():
    return render_template(
        "tableau_bord.html",
        ind=statistiques.indicateurs(),
        top=statistiques.top_consultees(),
        par_pays=statistiques.par_pays(),
        pays_etudies=statistiques.pays_etudies(),
        par_domaine=statistiques.par_domaine(),
        par_type=statistiques.par_type(),
        audience=statistiques.audience_par_pays(),
        attente=productions.en_attente(),
    )


@bp.route("/production/<int:id_production>/decision", methods=["POST"])
def decision(id_production):
    """Décision de l'encadreur. Prototype sans authentification : l'encadreur
    est choisi dans la liste ; la base refuse tout validateur qui n'encadre
    pas la production (déclencheur RG-14)."""
    decision = request.form.get("decision")
    id_encadreur = request.form.get("id_encadreur", type=int)
    commentaire = request.form.get("commentaire", "").strip()[:500]
    if decision not in DECISIONS:
        flash("Décision inconnue.", "danger")
    elif decision == "rejetee" and not commentaire:
        flash("Un rejet doit être motivé par un commentaire (RG-15).", "danger")
    else:
        try:
            productions.decider(id_production, decision, id_encadreur, commentaire)
            flash(f"Production {DECISIONS[decision]}.", "success")
        except pymysql.MySQLError as exc:
            flash(message_erreur_base(exc), "danger")
    return redirect(url_for("tableau_bord.tableau_bord") + "#validation")
