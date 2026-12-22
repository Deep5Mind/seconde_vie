"""Seconde Vie : prototype (MVP) de la plateforme d'archivage et de valorisation
des productions académiques et techniques des étudiants africains.

Groupe 6 (groupe6), ISE 2, ENSAE Dakar, 2026-2027.

Organisation du code :
    config.py      lecture de la configuration (.env ou variables Render)
    db.py          connexion MariaDB, transactions, messages d'erreur
    acces.py       personne connectée, droits de lecture et de modification
    fichiers.py    PDF déposés, rangés dans la base
    requetes/      requêtes SQL (reprises de sql/05_requetes.sql), une par besoin
    routes/        pages de l'application (un blueprint par écran)
    templates/     gabarits HTML (Jinja2 + Bootstrap 5)
"""
import click
import pymysql
from flask import Flask, render_template
from werkzeug.middleware.proxy_fix import ProxyFix

from .config import Config
from .db import fermer_db
from . import acces, libelles


def create_app(config=Config):
    app = Flask(__name__)
    app.config.from_object(config)
    app.teardown_appcontext(fermer_db)
    if app.config["EN_LIGNE"]:  # l'hébergeur reçoit le https à notre place et nous le signale
        app.wsgi_app = ProxyFix(app.wsgi_app, x_proto=1, x_host=1)
    app.before_request(acces.charger_compte)
    app.before_request(acces.verifier_jeton)

    from .routes import administration, catalogue, compte, depot, etudiants, tableau_bord
    for module in (administration, catalogue, compte, depot, etudiants, tableau_bord):
        app.register_blueprint(module.bp)

    # Libellés et filtres disponibles dans tous les gabarits
    app.jinja_env.filters["date_fr"] = libelles.date_fr
    app.jinja_env.globals.update(
        STATUTS=libelles.STATUTS, VISIBLES=libelles.VISIBLES, COULEUR_STATUT=libelles.COULEUR_STATUT,
        ROLES_AUTEUR=libelles.ROLES_AUTEUR, ROLES_ENCADRANT=libelles.ROLES_ENCADRANT,
        TYPES_RESSOURCE=libelles.TYPES_RESSOURCE, LANGUES=libelles.LANGUES,
        TYPES_LIEN=libelles.TYPES_LIEN, NIVEAUX_MAITRISE=libelles.NIVEAUX_MAITRISE,
        NIVEAUX_ACCES=libelles.NIVEAUX_ACCES, AIDE_ACCES=libelles.AIDE_ACCES, jeton=acces.jeton,
    )

    @app.errorhandler(400)
    def demande_invalide(_e):
        return render_template("erreur.html", code=400,
                               message="Le formulaire a expiré ou la demande est incomplète. "
                                       "Revenez à la page précédente, rechargez-la et recommencez."), 400

    @app.errorhandler(404)
    def introuvable(_e):
        return render_template("erreur.html", code=404,
                               message="Cette page n'existe pas, ou la production n'est pas encore publiée."), 404

    @app.errorhandler(413)
    def trop_lourd(_e):
        return render_template("erreur.html", code=413,
                               message="Le fichier dépasse 10 Mo. Allégez le PDF ou donnez son adresse web."), 413

    @app.errorhandler(pymysql.err.OperationalError)
    def base_injoignable(_e):
        # Message volontairement général : aucun paramètre de connexion n'est affiché.
        return render_template("erreur.html", code=503,
                               message="La base de données est injoignable. En local, vérifiez que MariaDB "
                                       "(XAMPP) est démarré et que le fichier .env est renseigné."), 503

    @app.cli.command("mdp-demo")
    @click.option("--tous", is_flag=True, help="Remplace aussi les mots de passe déjà choisis.")
    def mdp_demo(tous):
        """Choisit le mot de passe des comptes du jeu d'essai (rien n'est écrit dans un fichier)."""
        from .requetes import comptes
        mdp = click.prompt("Mot de passe de démonstration (8 caractères au moins)",
                           hide_input=True, confirmation_prompt="Le même, pour vérifier")
        if len(mdp) < 8:
            raise click.ClickException("Au moins 8 caractères.")
        click.echo(f"{comptes.definir_mots_de_passe(mdp, tous)} comptes activés.")

    return app
