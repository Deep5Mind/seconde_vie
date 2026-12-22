"""Formulaires des auteurs : dépôt, nouvelle version et modification de la notice."""
import datetime as dt
import re

import pymysql
from flask import Blueprint, abort, flash, g, redirect, render_template, request, url_for

from ..acces import connexion_requise, peut_modifier
from ..db import message_erreur_base
from ..fichiers import est_url, pdf_valide
from ..libelles import LANGUES, LICENCES, NIVEAUX_ACCES, TYPES_RESSOURCE
from ..requetes import comptes, etudiants, productions, referentiels

bp = Blueprint("depot", __name__)

# Choix de l'auteur : mettre en ligne tout de suite, ou demander une vérification.
PUBLICATION = {"directe": "publiee", "verification": "soumise"}


def _entier(valeur):
    try:
        return int(valeur)
    except (TypeError, ValueError):
        return None


def _mots_cles(texte):
    """« chômage ; emploi, Sénégal » -> ['chômage', 'emploi', 'Sénégal'] sans doublon."""
    vus, mots = set(), []
    for m in re.split(r"[,;\n]", texte or ""):
        m = m.strip()[:80]
        if m and m.lower() not in vus:
            vus.add(m.lower())
            mots.append(m)
    return mots[:10]


def _document(erreurs):
    """Lit le PDF joint ou l'adresse saisie : renvoie (octets ou None, adresse)."""
    fichier, url_pdf = request.files.get("fichier_pdf"), request.form.get("url_pdf", "").strip()
    if fichier and fichier.filename:
        if pdf_valide(fichier):
            return fichier.read(), ""
        erreurs.append("Le fichier doit être un PDF.")
    elif not est_url(url_pdf):
        erreurs.append("Joignez le PDF ou indiquez son adresse web (https://...).")
    return None, url_pdf[:500]


def _notice_modifiable(id_production):
    """RG-28 : page réservée aux auteurs de la production."""
    p = productions.notice(id_production)
    if p is None or not peut_modifier(id_production):
        abort(404)
    return p


def _references_formulaire(coauteurs=(), pays=()):
    """Listes du formulaire ; coauteurs et pays déjà choisis sont repris après une erreur."""
    tous = referentiels.tous_les_pays()
    return dict(types=referentiels.types_production(), domaines=referentiels.domaines(),
                pays=[{"id": p["id_pays"], "nom": p["nom_pays"]} for p in tous],
                pays_choisis=[{"id": p["id_pays"], "nom": p["nom_pays"]} for p in tous if p["id_pays"] in pays],
                coauteurs=etudiants.par_ids(coauteurs),
                langues=LANGUES, licences=LICENCES, types_ressource=TYPES_RESSOURCE)


@bp.route("/deposer", methods=["GET", "POST"])
@connexion_requise("etudiant")
def deposer():
    f = request.form
    if request.method == "POST":
        erreurs = []
        d = {
            "titre": f.get("titre", "").strip(),
            "resume": f.get("resume", "").strip(),
            "date_publication": f.get("date_publication", ""),
            "langue": f.get("langue", "fr"),
            "licence": f.get("licence", "CC-BY-4.0"),
            "niveau_acces": f.get("niveau_acces", "public"),
            "id_type": _entier(f.get("id_type")),
            "id_domaine": _entier(f.get("id_domaine")),
            "statut": PUBLICATION.get(f.get("publication")),
            "id_auteur": g.compte["id_etudiant"],     # l'auteur principal est la personne connectée
            "coauteurs": [],
            "mots_cles": _mots_cles(f.get("mots_cles")),
            "pays": sorted({i for i in map(_entier, f.getlist("pays")) if i}),
            "note": f.get("note", "").strip() or "Version initiale.",
            "ressources": [],
        }
        for i in sorted({i for i in map(_entier, f.getlist("coauteurs")) if i}):
            if i != d["id_auteur"]:
                d["coauteurs"].append(i)

        # Contrôles de saisie (les mêmes règles sont garanties par la base).
        if len(d["titre"]) < 10:
            erreurs.append("Le titre doit compter au moins 10 caractères.")
        if len(d["resume"]) < 80:
            erreurs.append("Le résumé doit compter au moins 80 caractères : il sert à la recherche.")
        try:
            dt.date.fromisoformat(d["date_publication"])
        except ValueError:
            erreurs.append("La date de publication est invalide.")
        if d["langue"] not in LANGUES or d["licence"] not in LICENCES or d["niveau_acces"] not in NIVEAUX_ACCES:
            erreurs.append("Langue, licence ou niveau d'accès inconnu.")
        if not all([d["id_type"], d["id_domaine"]]):
            erreurs.append("Le type et le domaine sont obligatoires.")
        if not d["statut"]:
            erreurs.append("Choisissez de publier maintenant ou de faire vérifier le travail.")

        for k in range(1, 4):
            url = f.get(f"ressource_url_{k}", "").strip()
            if url:
                typ = f.get(f"ressource_type_{k}", "autre")
                if not est_url(url) or typ not in TYPES_RESSOURCE:
                    erreurs.append(f"La ressource {k} doit être une adresse web complète (https://...).")
                else:
                    d["ressources"].append({"type": typ, "url": url[:500],
                                            "libelle": f.get(f"ressource_libelle_{k}", "").strip()[:150]
                                            or TYPES_RESSOURCE[typ]})

        d["pdf"], d["url_pdf"] = _document(erreurs)
        if erreurs:
            for e in erreurs:
                flash(e, "danger")
            return render_template("production/formulaire.html", ref=_references_formulaire(d["coauteurs"], d["pays"]), saisie=f), 400

        try:
            id_production, code = productions.deposer(d)
        except pymysql.MySQLError as exc:
            flash(message_erreur_base(exc), "danger")
            return render_template("production/formulaire.html", ref=_references_formulaire(d["coauteurs"], d["pays"]), saisie=f), 400
        flash(f"Production enregistrée sous le code {code}. "
              + ("Elle est en ligne, avec la mention « Non vérifiée »." if d["statut"] == "publiee"
                 else "Elle sera en ligne après l'accord d'un encadreur."), "success")
        return redirect(url_for("catalogue.detail", id_production=id_production))

    return render_template("production/formulaire.html", ref=_references_formulaire(),
                           saisie={"date_publication": dt.date.today().isoformat()})


@bp.route("/production/<int:id_production>/modifier", methods=["GET", "POST"])
@connexion_requise("etudiant")
def modifier(id_production):
    """Niveau d'accès à tout moment ; titre et résumé seulement avant la validation (RG-29)."""
    p = _notice_modifiable(id_production)
    figee = p["statut_validation"] == "validee"
    # RG-30 : un travail confié à un encadreur attend sa décision, l'auteur ne choisit plus.
    choix_libre = not figee and not comptes.encadreurs_de(id_production)
    if request.method == "POST":
        f = request.form
        niveau, titre, resume = f.get("niveau_acces"), f.get("titre", "").strip()[:255], f.get("resume", "").strip()
        if niveau not in NIVEAUX_ACCES:
            flash("Niveau d'accès inconnu.", "danger")
        elif choix_libre and f.get("publication") not in PUBLICATION:
            flash("Choisissez de publier maintenant ou de faire vérifier le travail.", "danger")
        elif not figee and (len(titre) < 10 or len(resume) < 80):
            flash("Le titre doit compter au moins 10 caractères et le résumé au moins 80.", "danger")
        else:
            try:
                if figee:
                    productions.modifier(id_production, niveau)
                else:
                    statut = PUBLICATION[f["publication"]] if choix_libre else "soumise"
                    productions.modifier(id_production, niveau, titre, resume, statut)
            except pymysql.MySQLError as exc:
                flash(message_erreur_base(exc), "danger")
            else:
                flash("Modification enregistrée." if figee or statut == "publiee"
                      else "Modification enregistrée ; la production attend d'être vérifiée.", "success")
                return redirect(url_for("catalogue.detail", id_production=id_production))
        p = dict(p, titre=p["titre"] if figee else titre, resume=p["resume"] if figee else resume)
    return render_template("production/modifier.html", p=p, figee=figee, choix_libre=choix_libre)


@bp.route("/production/<int:id_production>/nouvelle-version", methods=["GET", "POST"])
@connexion_requise("etudiant")
def nouvelle_version(id_production):
    p = _notice_modifiable(id_production)          # RG-10 et RG-28
    actuelle = p["version_courante"] or "v0.9"
    mineure, majeure = productions.numeros_suivants(actuelle)

    if request.method == "POST":
        f = request.form
        numero = majeure if f.get("nature") == "majeure" else mineure
        note = f.get("note", "").strip()
        erreurs = []
        if len(note) < 15:
            erreurs.append("Décrivez ce qui change dans cette version (15 caractères au moins).")
        pdf, url_pdf = _document(erreurs)
        if erreurs:
            for e in erreurs:
                flash(e, "danger")
        else:
            try:
                productions.ajouter_version(id_production, p["code_production"], numero, note,
                                            g.compte["id_etudiant"], pdf, url_pdf)
            except pymysql.MySQLError as exc:
                flash(message_erreur_base(exc), "danger")
            else:
                flash(f"Version {numero} enregistrée ; elle devient la version courante. "
                      f"La version {actuelle} reste consultable dans l'historique.", "success")
                return redirect(url_for("catalogue.detail", id_production=id_production) + "#versions")

    return render_template("production/nouvelle_version.html", p=p, versions=productions.versions(id_production),
                           mineure=mineure, majeure=majeure)
