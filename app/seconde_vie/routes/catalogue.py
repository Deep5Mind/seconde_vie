"""Pages publiques : accueil et recherche, fiche détaillée, téléchargement,
partage et export BibTeX."""
import io
import math
import os
from urllib.parse import quote

from flask import (Blueprint, abort, current_app, flash, g, redirect, render_template,
                   request, send_file, session, url_for, Response)

from ..acces import peut_modifier, peut_voir
from ..fichiers import est_url, relire
from ..libelles import CANAUX_PARTAGE, VISIBLES
from ..requetes import catalogue, productions, referentiels

bp = Blueprint("catalogue", __name__)

FILTRES = ("q", "pays", "pays_etudie", "etablissement", "domaine", "type", "mot_cle", "langue", "annee", "tri")


def _notice_lisible(id_production):
    """Notice de la production, si la personne a le droit de la lire (RG-26).
    Sinon : 404 tant qu'elle n'est pas en ligne, page « accès restreint » ensuite."""
    p = productions.notice(id_production)
    if p is None:
        abort(404)
    if not peut_voir(p):
        if p["statut_validation"] not in VISIBLES:
            abort(404)
        abort(Response(render_template("production/acces_restreint.html", p=p,
                                       auteurs=productions.auteurs(id_production)), 403))
    return p


def _enregistrer(id_production, type_interaction, **details):
    productions.enregistrer_interaction(id_production, type_interaction,
                                        id_compte=g.compte["id_compte"] if g.compte else None, **details)


@bp.route("/")
def accueil():
    filtres = {k: request.args.get(k, "").strip() for k in FILTRES}
    page = max(1, request.args.get("page", 1, type=int))
    par_page = current_app.config["RESULTATS_PAR_PAGE"]
    resultats, total = catalogue.rechercher(filtres, page, par_page, connecte=bool(g.compte))
    return render_template(
        "index.html",
        filtres=filtres, resultats=resultats, total=total, page=page,
        nb_pages=max(1, math.ceil(total / par_page)),
        chiffres=catalogue.chiffres_cles(connecte=bool(g.compte)),
        ref=dict(pays=referentiels.pays_etablissements(), pays_etudies=referentiels.pays_etudies(),
                 etablissements=referentiels.etablissements(), domaines=referentiels.domaines(),
                 types=referentiels.types_production(), mots=referentiels.mots_cles_utilises(),
                 annees=referentiels.annees_publication()),
        filtre_actif=any(filtres[k] for k in FILTRES if k != "tri"),
    )


@bp.route("/production/<int:id_production>")
def detail(id_production):
    p = _notice_lisible(id_production)
    # Incrémentation automatique du compteur de vues : une consultation par
    # session et par production, et seulement pour une production en ligne.
    if p["statut_validation"] in VISIBLES:
        vues = session.get("vues", [])
        if id_production not in vues:
            _enregistrer(id_production, "consultation")
            session["vues"] = (vues + [id_production])[-200:]
            p["nb_consultations"] += 1
    return render_template(
        "production/detail.html", p=p,
        versions=productions.versions(id_production),
        auteurs=productions.auteurs(id_production),
        encadrants=productions.encadrants(id_production),
        ressources=productions.ressources(id_production),
        mots_cles=productions.mots_cles(id_production),
        pays_couverts=productions.pays_couverts(id_production),
        citations=productions.citations_recues(id_production),
        canaux=CANAUX_PARTAGE, est_auteur=peut_modifier(id_production),
    )


@bp.route("/production/<int:id_production>/telecharger/<int:id_version>")
def telecharger(id_production, id_version):
    p = _notice_lisible(id_production)
    v = productions.version(id_production, id_version)
    if v is None:
        abort(404)
    lien = est_url(v["chemin_pdf"])
    contenu = None if lien else relire(id_version)
    if not lien and contenu is None:
        flash("Le fichier de cette version n'est pas dans la base.", "warning")
        return redirect(url_for("catalogue.detail", id_production=id_production) + "#versions")
    if p["statut_validation"] in VISIBLES:
        _enregistrer(id_production, "telechargement", id_version=id_version)
    if lien:
        return redirect(v["chemin_pdf"])
    return send_file(io.BytesIO(contenu), mimetype="application/pdf", as_attachment=True,
                     download_name=os.path.basename(v["chemin_pdf"]))


@bp.route("/production/<int:id_production>/partager", methods=["POST"])
def partager(id_production):
    p = _notice_lisible(id_production)
    canal = request.form.get("canal", "")
    if canal not in CANAUX_PARTAGE:
        abort(400)
    if p["statut_validation"] in VISIBLES:
        _enregistrer(id_production, "partage", canal=canal)
    lien = url_for("catalogue.detail", id_production=id_production, _external=True)
    texte = f"{p['titre']} ({p['code_production']}), sur Seconde Vie"
    cibles = {
        "whatsapp": f"https://wa.me/?text={quote(texte + ' ' + lien)}",
        "linkedin": f"https://www.linkedin.com/sharing/share-offsite/?url={quote(lien)}",
        "x": f"https://twitter.com/intent/tweet?text={quote(texte)}&url={quote(lien)}",
        "email": f"mailto:?subject={quote(texte)}&body={quote(lien)}",
    }
    if canal == "lien":
        flash(f"Lien à partager : {lien}", "info")
        return redirect(url_for("catalogue.detail", id_production=id_production))
    return redirect(cibles[canal])


@bp.route("/production/<int:id_production>/citer.bib")
def bibtex(id_production):
    """Export BibTeX : la production devient citable dans un mémoire en LaTeX."""
    p = _notice_lisible(id_production)
    noms = " and ".join(f"{a['nom'].title()}, {a['prenom']}" for a in productions.auteurs(id_production))
    entree = {"memoire": "mastersthesis", "rapport_stage": "techreport"}.get(p["code_type"], "misc")
    champs = [
        ("author", noms), ("title", p["titre"]), ("year", p["date_publication"].year),
        ("school" if entree == "mastersthesis" else "institution" if entree == "techreport" else "publisher",
         p["nom_etablissement"]),
        ("note", f"{p['libelle_type']}, version {p['version_courante'] or 'non déposée'}, "
                 f"licence {p['licence']}, archive Seconde Vie {p['code_production']}"),
        ("url", url_for("catalogue.detail", id_production=id_production, _external=True)),
    ]
    corps = ",\n".join(f"  {k} = {{{v}}}" for k, v in champs)
    texte = f"@{entree}{{{p['code_production']},\n{corps}\n}}\n"
    return Response(texte, mimetype="text/plain; charset=utf-8")
