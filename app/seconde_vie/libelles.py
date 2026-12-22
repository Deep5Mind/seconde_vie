"""Libellés français des codes stockés en base (statuts, rôles, types...).

La base conserve des codes courts et stables ('validee', 'coauteur') ;
l'interface les affiche avec ces libellés.
"""

STATUTS = {
    "brouillon": "Brouillon",
    "soumise": "À vérifier",
    "en_revision": "En révision",
    "publiee": "Non vérifiée",
    "validee": "Vérifiée",
    "rejetee": "Refusée",
}

# Statuts visibles dans le catalogue et les portfolios.
VISIBLES = ("publiee", "validee")

TYPES_ETABLISSEMENT = {"universite": "Université", "ecole": "École", "institut": "Institut",
                       "centre_recherche": "Centre de recherche"}

DIPLOMES = {"licence": "Licence", "master": "Master", "ingenieur": "Ingénieur", "doctorat": "Doctorat",
            "autre": "Autre diplôme"}

TITRES = ("Pr", "Dr", "M.", "Mme")

COULEUR_STATUT = {
    "brouillon": "secondary",
    "soumise": "info",
    "en_revision": "warning",
    "publiee": "secondary",
    "validee": "success",
    "rejetee": "danger",
}

ROLES_AUTEUR = {
    "auteur_principal": "Auteur principal",
    "coauteur": "Coauteur",
    "membre_equipe": "Membre de l'équipe",
}

ROLES_ENCADRANT = {
    "directeur": "Directeur",
    "co_encadrant": "Co-encadrant",
    "maitre_stage": "Maître de stage",
    "rapporteur": "Rapporteur",
}

TYPES_RESSOURCE = {
    "depot_code": "Dépôt de code",
    "application": "Application en ligne",
    "jeu_donnees": "Jeu de données",
    "presentation": "Présentation",
    "video": "Vidéo",
    "autre": "Autre ressource",
}

NIVEAUX_ACCES = {
    "public": "Public",
    "interne": "Interne",
    "restreint": "Restreint",
}

AIDE_ACCES = {
    "public": "tout le monde lit et télécharge",
    "interne": "seules les personnes connectées lisent et téléchargent",
    "restreint": "seuls les auteurs, leurs encadreurs et l'administrateur lisent et téléchargent",
}

LANGUES = {"fr": "Français", "en": "Anglais", "pt": "Portugais", "ar": "Arabe", "es": "Espagnol", "sw": "Swahili"}

LICENCES = ["CC-BY-4.0", "CC-BY-SA-4.0", "CC-BY-NC-4.0", "CC0-1.0", "MIT", "GPL-3.0", "tous_droits_reserves"]

TYPES_LIEN = {
    "github": "GitHub", "gitlab": "GitLab", "linkedin": "LinkedIn", "google_scholar": "Google Scholar",
    "orcid": "ORCID", "kaggle": "Kaggle", "site_personnel": "Site personnel", "autre": "Autre",
}

NIVEAUX_MAITRISE = {"debutant": "Débutant", "intermediaire": "Intermédiaire", "avance": "Avancé", "expert": "Expert"}

CANAUX_PARTAGE = {"whatsapp": "WhatsApp", "linkedin": "LinkedIn", "email": "Courriel", "x": "X", "lien": "Copier le lien"}

MOIS = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août",
        "septembre", "octobre", "novembre", "décembre"]


def date_fr(d):
    """15 juillet 2025 (accepte date, datetime ou None)."""
    if not d:
        return ""
    return f"{d.day} {MOIS[d.month - 1]} {d.year}"
