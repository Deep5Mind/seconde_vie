"""Accès à MariaDB : une connexion par requête HTTP, fermée automatiquement.

Toutes les requêtes passent par des paramètres liés (%s) : aucune valeur
saisie par un utilisateur n'est concaténée dans le texte SQL, ce qui
protège la base contre l'injection SQL.
"""
from contextlib import contextmanager

import pymysql
from flask import current_app, g

MODE_SQL = ("STRICT_ALL_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,"
            "ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION")


def get_db():
    """Ouvre (une seule fois par requête) la connexion à la base."""
    if "db" not in g:
        p = current_app.config["BASE"]
        options = dict(
            host=p["host"], port=p["port"], user=p["user"], password=p["password"],
            database=p["database"], charset="utf8mb4",
            cursorclass=pymysql.cursors.DictCursor, autocommit=False,
            init_command=f"SET SESSION sql_mode = '{MODE_SQL}'",
            connect_timeout=5,
        )
        if current_app.config.get("DB_SSL"):
            options["ssl"] = {"ssl": {}}
        g.db = pymysql.connect(**options)
    return g.db


def fermer_db(_exc=None):
    db = g.pop("db", None)
    if db is not None:
        db.close()


def lire_tout(sql, params=None):
    with get_db().cursor() as cur:
        cur.execute(sql, params or ())
        return cur.fetchall()


def lire_un(sql, params=None):
    with get_db().cursor() as cur:
        cur.execute(sql, params or ())
        return cur.fetchone()


def lire_valeur(sql, params=None):
    ligne = lire_un(sql, params)
    return next(iter(ligne.values())) if ligne else None


def executer(sql, params=None):
    """Exécute un ordre isolé et le valide (COMMIT) aussitôt."""
    db = get_db()
    with db.cursor() as cur:
        cur.execute(sql, params or ())
        dernier_id = cur.lastrowid
    db.commit()
    return dernier_id


@contextmanager
def transaction():
    """Bloc transactionnel : COMMIT si tout passe, ROLLBACK à la première erreur.

        with transaction() as cur:
            cur.execute(...)
            cur.execute(...)
    """
    db = get_db()
    cur = db.cursor()
    try:
        yield cur
        db.commit()
    except Exception:
        db.rollback()
        raise
    finally:
        cur.close()


def message_erreur_base(exc):
    """Traduit une erreur MariaDB en message lisible, sans détail technique.

    Les règles de gestion programmées dans les déclencheurs (SIGNAL 45000)
    renvoient déjà un texte « RG-xx : ... » que l'on peut afficher tel quel.
    """
    code = exc.args[0] if getattr(exc, "args", None) else None
    texte = exc.args[1] if getattr(exc, "args", None) and len(exc.args) > 1 else ""
    if code == 1644:            # SIGNAL d'un déclencheur
        return texte
    if code == 1062:            # doublon sur une clé unique
        return "Cette valeur existe déjà (contrainte d'unicité)."
    if code in (1451, 1452):    # intégrité référentielle
        return "Opération refusée : elle casserait un lien entre deux tables."
    if code in (3819, 4025):    # CHECK
        return "Une valeur saisie ne respecte pas les règles de la base."
    return "La base de données a refusé l'opération."
