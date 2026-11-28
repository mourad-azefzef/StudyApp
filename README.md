# Pack livrables StudyApp

A dezipper **dans C:\Users\moura\study-app** (il fusionne avec ton projet, rien n'est ecrase sauf si le fichier existe deja).

Contenu : deploy/ (Docker Compose, Nginx, certificat, sauvegarde/restauration), backend/Api/Dockerfile,
backend/Tests (xUnit), apply-patches.ps1, docs/ (installation, administration, tests, conformite).

## Demarrage rapide (serveur local)
1. `.\apply-patches.ps1`  (une seule fois, depuis la racine)
2. `cd deploy` puis `copy .env.example .env` et modifier les 2 valeurs
3. `.\scripts\gen-cert.ps1 <IP-DU-SERVEUR>`
4. `docker compose up -d --build`
5. Verifier : https://<IP-DU-SERVEUR>/swagger  (le certificat auto-signe affiche un avertissement : normal)

Voir docs/INSTALLATION.md pour le detail et le mobile.
Ces fichiers n'ont pas ete executes par l'auteur : voir docs/RAPPORT_TESTS.md pour les verifier.
