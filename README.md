# Seconde Vie

Base de données de centralisation, d'archivage et de valorisation des productions académiques et techniques des étudiants africains.
Projet du **Groupe 6 (`groupe6`)**, ISE 2, ENSAE Dakar, cours de bases de données, 2026-2027.

Seconde Vie réunit dans une même base les mémoires, analyses statistiques, applications, jeux de données et rapports produits par les étudiants des écoles et universités africaines. Chaque production garde l'historique complet de ses versions (PDF, code, données), ses auteurs et encadreurs, et ses indicateurs de visibilité (consultations, téléchargements, partages, citations).

## Contenu du dossier

```
seconde_vie/
├── README.md
├── sql/
│   ├── schema.sql            création de la base : 23 tables, 3 vues, 3 déclencheurs
│   ├── seed.sql              jeu d'essai (17 productions, 24 versions, 1 984 interactions)
│   ├── queries.sql           requêtes métier : recherche, fiche, portfolio, classements, statistiques, mises à jour
│   ├── tests_integrite.sql   15 tests des contraintes d'intégrité (tout est annulé à la fin)
│   └── securite.sql          rôles et droits (GRANT, REVOKE), non exécuté par défaut
├── modelisation/
│   ├── mcd_seconde_vie_vue_ensemble.png / .svg   MCD MERISE, vue d'ensemble
│   ├── mcd_vue_a_ … mcd_vue_d_ (.png / .svg)       MCD détaillé par bloc
│   ├── mcd_seconde_vie.mmd                        MCD en Mermaid (erDiagram)
│   ├── mcd_seconde_vie_mermaid.png                rendu du fichier Mermaid
│   └── mld_seconde_vie.dbml                       modèle logique et physique en DBML (dbdiagram.io)
├── docs/
│   ├── groupe6_seconde_vie_centralisation_archivage_productions_academiques.docx   présentation (5 pages)
│   ├── groupe6_seconde_vie_dossier_modelisation.docx                              dossier de modélisation
│   ├── groupe6_seconde_vie_specification_ecrans.docx                              document des écrans
│   └── captures/             captures d'écran de l'application
└── app/                      prototype web (Python, Flask, Jinja2, Bootstrap)
    ├── run.py                point d'entrée (python run.py en local, gunicorn run:app sur Render)
    ├── requirements.txt
    ├── .env.example          modèle de configuration, sans aucun secret
    ├── render.yaml           déploiement sur Render
    └── seconde_vie/          code de l'application (config, accès aux données, routes, gabarits)
```

## 1. Créer la base (MariaDB 10.4, XAMPP)

Démarrer MySQL depuis le panneau XAMPP, puis, dans un terminal placé dans le dossier `seconde_vie` :

```
mysql -u <utilisateur> -p --default-character-set=utf8mb4 < sql/schema.sql
mysql -u <utilisateur> -p --default-character-set=utf8mb4 < sql/seed.sql
mysql -u <utilisateur> -p --default-character-set=utf8mb4 --table < sql/queries.sql
mysql -u <utilisateur> -p --default-character-set=utf8mb4 --force --table < sql/tests_integrite.sql
```

`schema.sql` supprime puis recrée la base `seconde_vie` : relancer `schema.sql` puis `seed.sql` remet toujours la base dans son état de départ. Les tests T01 à T14 de `tests_integrite.sql` doivent tous échouer (c'est le but) ; l'option `--force` permet au script d'aller jusqu'au bout.

## 2. Lancer l'application en local

Python 3.10 ou plus récent.

```
cd app
pip install -r requirements.txt
copy .env.example .env
python run.py
```

Renseigner ensuite dans `.env` l'utilisateur et le mot de passe MariaDB, ainsi qu'une clé `SECRET_KEY` aléatoire. Le fichier `.env` reste sur la machine : il est exclu du dépôt par `.gitignore` et ne doit jamais être partagé. L'application répond sur http://127.0.0.1:5000.

Écrans disponibles : catalogue et recherche (`/`), fiche d'une production avec l'historique de ses versions, dépôt d'une production (`/deposer`), nouvelle version, liste des étudiants et portfolio, tableau de bord avec la file de validation (`/tableau-de-bord`).

## 3. Déployer sur Render

1. Créer une base MariaDB 10.4 ou plus récente accessible depuis Internet, puis y charger `sql/schema.sql` (sans les lignes `DROP DATABASE` et `CREATE DATABASE` si l'hébergeur crée la base lui-même) et `sql/seed.sql`. Un serveur MySQL 8 ne convient pas tel quel, car il refuse les contraintes CHECK posées sur des colonnes de clé étrangère.
2. Publier le dossier sur GitHub, puis créer sur Render un service à partir de `app/render.yaml`.
3. Saisir `DATABASE_URL` dans le tableau de bord Render (format `mysql://utilisateur:motdepasse@hote:port/seconde_vie`) ; `SECRET_KEY` est générée par Render.

Sur l'offre gratuite de Render, le disque du service n'est pas conservé entre deux déploiements : les PDF déposés en ligne doivent être donnés par une adresse (lien https) ou stockés sur un disque persistant.

## 4. Sécurité

* Aucun mot de passe, aucune clé et aucun identifiant de base ne figure dans les fichiers livrés : ils sont lus dans `.env` (local) ou dans les variables d'environnement de Render.
* `sql/securite.sql` crée quatre rôles (lecteur, analyste, application, administrateur) selon le principe du moindre privilège ; les mots de passe y sont masqués par `***` et se saisissent au moment de l'exécution.
* Les étudiants, encadreurs et productions du jeu d'essai sont fictifs (adresses en `.edu.test`) ; seuls les noms des établissements sont réels.

## 5. Évolutions prévues

Comptes et authentification (étudiant, encadreur, administrateur), modération des dépôts, export BibTeX enrichi et identifiants pérennes (DOI), moissonnage OAI-PMH, recherche plein texte multilingue, tableau de bord par établissement.
