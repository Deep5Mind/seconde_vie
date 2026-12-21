"""Pages publiques : accueil et recherche, fiche détaillée, téléchargement,
partage et export BibTeX."""
import math
import os
from urllib.parse import quote

from flask import (Blueprint, abort, current_app, flash, redirect, render_template,
                   request, send_file, session, url_for, Response)

from ..fichiers import chemin_absolu, est_url
from ..libelles import CANAUX_PARTAGE
from ..requetes import catalogue, productions, referentiels

bp = Blueprint("catalogue", __name__)

FILTRES = ("q", "pays", "pays_etudie", "etablissement", "domaine", "type", "mot_cle", "langue", "annee", "tri")


@bp.route("/")
def accueil():
    filtres = {k: request.args.get(k, "").strip() for k in FILTRES}
    page = max(1, request.args.get("page", 1, type=int))
    par_page = current_app.config["RESULTATS_PAR_PAGE"]
    resultats, total = catalogue.rechercher(filtres, page, par_page)
    return render_template(
        "index.html",
        filtres=filtres, resultats=resultats, total=total, page=page,
        nb_pages=max(1, math.ceil(total / par_page)),
        chiffres=catalogue.chiffres_cles(),
        ref=dict(pays=referentiels.pays_etablissements(), tous_pays=referentiels.tous_les_pays(),
                 etablissements=referentiels.etablissements(), domaines=referentiels.domaines(),
                 types=referentiels.types_production(), mots=referentiels.mots_cles_utilises(),
                 annees=referentiels.annees_publication()),
        filtre_actif=any(filtres[k] for k in FILTRES if k != "tri"),
    )


@bp.route("/production/<int:id_production>")
def detail(id_production):
    p = productions.notice(id_production)
    if p is None:
        abort(404)
    # Incrémentation automatique du compteur de vues : une consultation par
    # session et par production, et seulement pour une production publique.
    if p["statut_validation"] == "validee":
        vues = session.get("vues", [])
        if id_production not in vues:
            productions.enregistrer_interaction(id_production, "consultation")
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
        canaux=CANAUX_PARTAGE,
    )


@bp.route("/production/<int:id_production>/telecharger/<int:id_version>")
def telecharger(id_production, id_version):
    v = productions.version(id_production, id_version)
    if v is None:
        abort(404)
    publique = productions.statut(id_production) == "validee"
    if est_url(v["chemin_pdf"]):
        if publique:
            productions.enregistrer_interaction(id_production, "telechargement", id_version=id_version)
        return redirect(v["chemin_pdf"])
    try:
        absolu = chemin_absolu(v["chemin_pdf"])
    except ValueError:
        abort(400)
    if not os.path.isfile(absolu):
        flash("Ce PDF n'est pas présent dans le prototype : le jeu d'essai référence des fichiers fictifs. "
              "Les documents déposés par le formulaire, eux, sont bien téléchargeables.", "warning")
        return redirect(url_for("catalogue.detail", id_production=id_production) + "#versions")
    if publique:
        productions.enregistrer_interaction(id_production, "telechargement", id_version=id_version)
    return send_file(absolu, mimetype="application/pdf", as_attachment=True,
                     download_name=os.path.basename(absolu))


@bp.route("/production/<int:id_production>/partager", methods=["POST"])
def partager(id_production):
    p = productions.notice(id_production)
    canal = request.form.get("canal", "")
    if p is None or canal not in CANAUX_PARTAGE:
        abort(400)
    if p["statut_validation"] == "validee":
        productions.enregistrer_interaction(id_production, "partage", canal=canal)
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
    p = productions.notice(id_production)
    if p is None:
        abort(404)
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
