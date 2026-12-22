"""Mini tableau de bord : chiffres de la plateforme, sans donnée personnelle."""
from flask import Blueprint, render_template

from ..requetes import statistiques

bp = Blueprint("tableau_bord", __name__)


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
    )
