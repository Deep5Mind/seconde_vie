"""PDF déposés : le contenu est rangé dans la base (table fichier_pdf).

La colonne chemin_pdf contient soit une adresse web (https://...), soit le nom
de rangement « depots/<code>/<code>_<version>.pdf ». Dans ce second cas, le
fichier est découpé en morceaux de 400 Ko dans fichier_pdf : il survit aux
redémarrages de l'hébergeur et passe sous la limite d'envoi de MariaDB
(1 Mo par défaut avec XAMPP). Le nom d'origine choisi par l'utilisateur
n'est jamais utilisé.
"""
from .db import lire_tout

TAILLE_MORCEAU = 400 * 1024


def est_url(chemin):
    return chemin.startswith("https://") or chemin.startswith("http://")


def chemin_relatif(code, numero):
    return f"depots/{code}/{code}_{numero}.pdf"


def pdf_valide(fichier):
    """Contrôle simple : extension .pdf et signature « %PDF » en tête de fichier."""
    if not fichier or not fichier.filename.lower().endswith(".pdf"):
        return False
    debut = fichier.stream.read(4)
    fichier.stream.seek(0)
    return debut == b"%PDF"


def taille_ko(octets):
    return max(1, round(len(octets) / 1024))


def ranger(cur, id_version, octets):
    """Écrit le PDF morceau par morceau, dans la transaction du dépôt."""
    for n, debut in enumerate(range(0, len(octets), TAILLE_MORCEAU), start=1):
        cur.execute("INSERT INTO fichier_pdf (id_version, numero_morceau, contenu) VALUES (%s, %s, %s)",
                    (id_version, n, octets[debut:debut + TAILLE_MORCEAU]))


def relire(id_version):
    """Recolle les morceaux ; renvoie None si la version n'a pas de fichier en base."""
    morceaux = lire_tout("SELECT contenu FROM fichier_pdf WHERE id_version = %s ORDER BY numero_morceau", (id_version,))
    return b"".join(m["contenu"] for m in morceaux) or None
