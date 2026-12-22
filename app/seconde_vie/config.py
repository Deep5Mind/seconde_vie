"""Configuration de l'application, lue dans les variables d'environnement.

En local, les valeurs viennent du fichier .env (copié depuis .env.example) ;
sur Render, elles sont saisies dans l'onglet « Environment » du service.
Aucun secret n'est écrit dans le code : un mot de passe absent reste vide.
"""
import os
from urllib.parse import urlparse, unquote

from dotenv import load_dotenv

# Le fichier .env est cherché dans le dossier app/ (parent du paquet).
DOSSIER_APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
load_dotenv(os.path.join(DOSSIER_APP, ".env"))


def _parametres_base():
    """Paramètres de connexion MariaDB/MySQL.

    Deux façons de les fournir :
      * DATABASE_URL=mysql://utilisateur:motdepasse@hote:3306/seconde_vie
        (forme habituelle des hébergeurs) ;
      * ou les variables séparées DB_HOST, DB_PORT, DB_USER, DB_PASSWORD, DB_NAME.
    """
    url = os.getenv("DATABASE_URL", "").strip()
    if url:
        u = urlparse(url)
        return {
            "host": u.hostname or "localhost",
            "port": u.port or 3306,
            "user": unquote(u.username or ""),
            "password": unquote(u.password or ""),
            "database": (u.path or "/seconde_vie").lstrip("/") or "seconde_vie",
        }
    return {
        "host": os.getenv("DB_HOST", "127.0.0.1"),
        "port": int(os.getenv("DB_PORT", "3306")),
        "user": os.getenv("DB_USER", "root"),
        "password": os.getenv("DB_PASSWORD", ""),
        "database": os.getenv("DB_NAME", "seconde_vie"),
    }


class Config:
    # À fixer en ligne : sans elle, chaque processus tire la sienne et les connexions se perdent.
    SECRET_KEY = os.getenv("SECRET_KEY") or os.urandom(24).hex()
    # En ligne, l'hébergeur reçoit le https à notre place : Render pose RENDER, ailleurs on pose EN_LIGNE=1.
    EN_LIGNE = bool(os.getenv("RENDER")) or os.getenv("EN_LIGNE", "0") == "1"
    # Cookie de session : invisible pour JavaScript, limité au site, et en https seulement en ligne.
    SESSION_COOKIE_SAMESITE = "Lax"
    SESSION_COOKIE_SECURE = EN_LIGNE
    BASE = _parametres_base()
    # Connexion chiffrée vers une base hébergée : DB_SSL=1
    DB_SSL = os.getenv("DB_SSL", "0") == "1"
    MAX_CONTENT_LENGTH = 10 * 1024 * 1024  # 10 Mo par dépôt (les PDF sont rangés dans la base)
    RESULTATS_PAR_PAGE = 9
