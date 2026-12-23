# Seconde Vie

Base de données de centralisation, d'archivage et de valorisation des productions académiques et techniques des étudiants africains.
Projet du **Groupe 6 (`groupe6`)**, ISE 2, ENSAE Dakar, cours de bases de données, 2026-2027.

Seconde Vie réunit dans une même base les mémoires, analyses statistiques, applications, jeux de données et rapports produits par les étudiants des écoles et universités africaines. Chaque production garde l'historique complet de ses versions (PDF, code, données), ses auteurs et encadreurs, et ses indicateurs de visibilité (consultations, téléchargements, partages, citations).

## Contenu du dossier

```
seconde_vie/
├── README.md
├── render.yaml               déploiement de l'application sur Render
├── sql/
│   ├── 00_executer_tout.sql  crée la base puis lance 01, 02, 03 et 04 dans l'ordre
│   ├── 01_tables.sql         les 26 tables : acteurs, productions, ressources et visibilité
│   ├── 02_triggers.sql       les 3 triggers (règles de validation et de suppression)
│   ├── 03_vues.sql           les 4 vues (version courante, visibilité, catalogues interne et public)
│   ├── 04_donnees.sql        jeu d'essai (17 productions, 24 versions et leurs PDF, 33 comptes sans mot de passe)
│   ├── 05_requetes.sql       40 requêtes métier : recherche, fiche, portfolio, classements, statistiques, mises à jour
│   ├── 06_tests.sql          21 tests des contraintes d'intégrité (tout est annulé à la fin)
│   ├── 07_securite.sql       rôles et droits (GRANT, REVOKE), en local, non exécuté par défaut
│   ├── 08_mise_a_jour_publication.sql   mise à jour d'une base déjà installée, sans perte de données
│   └── 09_creer_administrateur.sql      transforme un compte étudiant en compte administrateur
├── modelisation/
│   ├── mcd_seconde_vie_vue_ensemble.png / .svg   MCD MERISE, vue d'ensemble
│   ├── mcd_vue_a_ … mcd_vue_e_ (.png / .svg)       MCD détaillé par thème
│   ├── mcd_seconde_vie.mmd                        MCD en Mermaid (erDiagram)
│   ├── mcd_seconde_vie_mermaid.png                rendu du fichier Mermaid
│   └── mld_seconde_vie.dbml                       modèle logique et physique en DBML (dbdiagram.io)
├── docs/
│   ├── groupe6_seconde_vie_centralisation_archivage_productions_academiques.docx   présentation (6 pages, plus la page de garde)
│   ├── groupe6_seconde_vie_dossier_modelisation.docx                              dossier de modélisation
│   ├── groupe6_seconde_vie_specification_ecrans.docx                              document des écrans
│   ├── groupe6_seconde_vie_guide_prise_en_main.docx                               guide de prise en main (3 pages)
│   └── captures/             captures d'écran de l'application
├── equipe/                   documents internes de l'équipe, à ne pas rendre
└── app/                      prototype web (Python, Flask, Jinja2, Bootstrap)
    ├── run.py                point d'entrée (python run.py en local, gunicorn run:app sur Render)
    ├── requirements.txt
    ├── .env.example          modèle de configuration, sans aucun secret
    └── seconde_vie/          code de l'application (config, accès aux données, routes, gabarits)
```

##  Évolutions prévues

Avis par courriel et mot de passe oublié, signalement d'un plagiat ou d'un fichier illisible, identifiants pérennes (DOI), moissonnage OAI-PMH, recherche plein texte multilingue, tableau de bord par établissement.
