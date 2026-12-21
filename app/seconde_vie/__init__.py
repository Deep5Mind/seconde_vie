"""Seconde Vie : prototype (MVP) de la plateforme d'archivage et de valorisation
des productions académiques et techniques des étudiants africains.

Groupe 6 (groupe6), ISE 2, ENSAE Dakar, 2026-2027.

Organisation du code :
    config.py      lecture de la configuration (.env ou variables Render)
    db.py          connexion MariaDB, transactions, messages d'erreur
    requetes/      requêtes SQL (reprises de sql/queries.sql), une par besoin
    routes/        pages de l'application (un blueprint par écran)
    templates/     gabarits HTML (Jinja2 + Bootstrap 5)
Pour ajouter plus tard l'authentification ou la modération, on ajoute un
blueprint dans routes/ sans toucher aux requêtes existantes.
"""
import pymysql
from flask import Flask, render_template

from .config import Config
from .db import fermer_db
from . import libelles


def create_app(config=Config):
    app = Flask(__name__)
    app.config.from_object(config)
    app.teardown_appcontext(fermer_db)

    from .routes import catalogue, depot, etudiants, tableau_bord
    for module in (catalogue, depot, etudiants, tableau_bord):
        app.register_blueprint(module.bp)

    # Libellés et filtres disponibles dans tous les gabarits
    app.jinja_env.filters["date_fr"] = libelles.date_fr
    app.jinja_env.globals.update(
        STATUTS=libelles.STATUTS, COULEUR_STATUT=libelles.COULEUR_STATUT,
        ROLES_AUTEUR=libelles.ROLES_AUTEUR, ROLES_ENCADRANT=libelles.ROLES_ENCADRANT,
        TYPES_RESSOURCE=libelles.TYPES_RESSOURCE, LANGUES=libelles.LANGUES,
        TYPES_LIEN=libelles.TYPES_LIEN, NIVEAUX_MAITRISE=libelles.NIVEAUX_MAITRISE,
    )

    @app.errorhandler(404)
    def introuvable(_e):
        return render_template("erreur.html", code=404,
                               message="Cette page ou cette production n'existe pas."), 404

    @app.errorhandler(pymysql.err.OperationalError)
    def base_injoignable(_e):
        # Message volontairement général : aucun paramètre de connexion n'est affiché.
        return render_template("erreur.html", code=503,
                               message="La base de données est injoignable. Vérifiez que MariaDB "
                                       "(XAMPP) est démarré et que le fichier .env est renseigné."), 503

    return app
