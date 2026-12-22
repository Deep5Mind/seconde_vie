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

## 1. Créer la base (MariaDB 10.4, XAMPP)

Démarrer MySQL depuis le panneau XAMPP, puis, dans un terminal placé dans le dossier `seconde_vie/sql` :

```
mysql -u <utilisateur> -p --abort-source-on-error --default-character-set=utf8mb4 -e "SOURCE 00_executer_tout.sql"
mysql -u <utilisateur> -p --default-character-set=utf8mb4 --table seconde_vie -e "SOURCE 05_requetes.sql"
mysql -u <utilisateur> -p --default-character-set=utf8mb4 --force --table seconde_vie -e "SOURCE 06_tests.sql"
```

La première commande crée toute la base et s'arrête à la première erreur. `00_executer_tout.sql` supprime puis recrée la base `seconde_vie` : le relancer remet toujours la base dans son état de départ. Les tests T01 à T18 de `06_tests.sql` doivent tous échouer (c'est le but), T19 échoue puis réussit, T20 réussit, T21 échoue ; l'option `--force` permet au script d'aller jusqu'au bout.

## 2. Lancer l'application en local

Python 3.10 ou plus récent.

```
cd app
pip install -r requirements.txt
copy .env.example .env
python -m flask --app run mdp-demo
python run.py
```

Avant la troisième commande, renseigner dans `.env` l'utilisateur et le mot de passe MariaDB, ainsi qu'une clé `SECRET_KEY` aléatoire. `mdp-demo` demande un mot de passe et l'attribue aux comptes du jeu d'essai ; il n'est écrit nulle part, et la commande est à relancer chaque fois que la base est recréée. Le fichier `.env` reste sur la machine : il est exclu du dépôt par `.gitignore` et ne doit jamais être partagé. L'application répond sur http://127.0.0.1:5000.

Écrans disponibles : catalogue et recherche (`/`), fiche d'une production avec l'historique de ses versions, dépôt (`/deposer`), nouvelle version, modification, liste des étudiants et portfolio, tableau de bord (`/tableau-de-bord`), connexion et inscription, espace personnel (`/mon-espace`) où l'étudiant lit ses messages, où l'encadreur vérifie les travaux confiés et où l'administrateur ajoute des encadreurs et leur confie les travaux.

Un auteur choisit de publier tout de suite (mention « Non vérifiée ») ou de faire vérifier son travail (mention « Vérifiée » après l'accord d'un encadreur). Pour créer un administrateur, s'inscrire sur le site puis exécuter `sql/09_creer_administrateur.sql` avec l'adresse de ce compte.

## 3. Mettre en ligne

1. Chez alwaysdata, créer une base MariaDB et un utilisateur depuis l'interface d'administration, puis importer dans phpMyAdmin, dans l'ordre, `01_tables.sql`, `02_triggers.sql`, `03_vues.sql` et `04_donnees.sql` (le fichier 00 ne sert qu'en local). Un serveur MySQL 8 ne convient pas tel quel, car il refuse les contraintes CHECK posées sur des colonnes de clé étrangère.
2. Activer les comptes de démonstration : sur son ordinateur, ajouter `DATABASE_URL` et `DB_SSL=1` dans `.env`, lancer `mdp-demo`, puis retirer ces deux lignes.
3. Publier le dossier dans un dépôt GitHub privé, puis créer sur Render un « Blueprint » à partir de ce dépôt (Render lit `render.yaml`).
4. Saisir `DATABASE_URL` dans le tableau de bord Render (format `mysql://utilisateur:motdepasse@hote:port/base`) ; `SECRET_KEY` est générée par Render.

L'offre gratuite d'alwaysdata n'accepte pas un compte qui ne contient qu'une base : y créer aussi un site « Python WSGI » (application `app/run.py`, dossier de travail `app/`, variables `DATABASE_URL`, `DB_SSL=1`, `SECRET_KEY`, `EN_LIGNE=1`). Ce site sert d'adresse de secours.

Le disque de Render est effacé à chaque redémarrage ; les PDF déposés n'en dépendent pas, car ils sont rangés dans la base (table `fichier_pdf`). Le service gratuit s'endort après 15 minutes sans visite et met environ une minute à se réveiller.

Les scripts ont été testés sur MariaDB 10.4.32 (XAMPP), pas encore sur la version de l'hébergeur.

## 4. Sécurité

* Aucun mot de passe, aucune clé et aucun identifiant de base ne figure dans les fichiers livrés : ils sont lus dans `.env` (local) ou dans les variables d'environnement de Render.
* Les mots de passe des comptes ne sont gardés que sous forme d'empreinte ; chaque formulaire porte un jeton lié à la session.
* `sql/07_securite.sql` crée quatre rôles (lecteur, analyste, application, administrateur) selon le principe du moindre privilège ; les mots de passe y sont masqués par `***` et se saisissent au moment de l'exécution.
* Les étudiants, encadreurs et productions du jeu d'essai sont fictifs (adresses en `.edu.test`) ; seuls les noms des établissements sont réels.

## 5. Évolutions prévues

Avis par courriel et mot de passe oublié, signalement d'un plagiat ou d'un fichier illisible, identifiants pérennes (DOI), moissonnage OAI-PMH, recherche plein texte multilingue, tableau de bord par établissement.
