"""Rangement des PDF déposés.

Le chemin enregistré en base (colonne chemin_pdf) est soit une adresse
web (https://...), soit un chemin relatif « depots/<code>/<code>_<version>.pdf »
résolu dans le dossier DOSSIER_FICHIERS. Le nom du fichier est fabriqué par
l'application : le nom d'origine choisi par l'utilisateur n'est jamais utilisé,
ce qui évite tout chemin malveillant.
"""
import os

from flask import current_app


def est_url(chemin):
    return chemin.startswith("https://") or chemin.startswith("http://")


def chemin_relatif(code, numero):
    return f"depots/{code}/{code}_{numero}.pdf"


def enregistrer_pdf(fichier, code, numero):
    """Enregistre le fichier téléversé et renvoie (chemin relatif, taille en Ko)."""
    relatif = chemin_relatif(code, numero)
    absolu = chemin_absolu(relatif)
    os.makedirs(os.path.dirname(absolu), exist_ok=True)
    fichier.save(absolu)
    return relatif, max(1, os.path.getsize(absolu) // 1024)


def chemin_absolu(relatif):
    racine = os.path.abspath(current_app.config["DOSSIER_FICHIERS"])
    absolu = os.path.abspath(os.path.join(racine, relatif))
    if not absolu.startswith(racine):          # protection contre « ../ »
        raise ValueError("Chemin de fichier refusé.")
    return absolu


def pdf_valide(fichier):
    """Contrôle simple : extension .pdf et signature « %PDF » en tête de fichier."""
    if not fichier or not fichier.filename.lower().endswith(".pdf"):
        return False
    debut = fichier.stream.read(4)
    fichier.stream.seek(0)
    return debut == b"%PDF"
