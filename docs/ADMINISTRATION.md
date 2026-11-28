# Guide d'administration

| Tache | Commande (dossier deploy) |
|---|---|
| Etat des services | `docker compose ps` |
| Logs API | `docker compose logs -f api` |
| Redemarrer | `docker compose restart api` |
| Mise a jour | `git pull` puis `docker compose up -d --build` |
| Sauvegarde | `./scripts/backup.sh` (cron 02:00) ou `backup.ps1` (Planificateur de taches) |
| Copie NAS | definir la variable `NAS_DIR` |
| Restauration | `./scripts/restore.sh backups/study_AAAAMMJJ_HHMMSS.sql.gz` |

## Sauvegardes
Retention 14 jours. **Tester la restauration chaque mois** sur une machine de test et noter la date dans ce document.

## Supervision locale (cahier 8.1)
Etat des services : `docker compose ps`. Disque/CPU/RAM : `docker stats`, ou installer Uptime Kuma / Netdata
(conteneurs supplementaires, non inclus). Base : `docker compose exec db pg_isready -U study`.

## Badges configurables (Module 6)
Table `Achievements` (Type, Threshold, RewardXp) modifiable en SQL sans redeploiement :
`docker compose exec db psql -U study -d study -c "UPDATE \"Achievements\" SET \"Threshold\"=36000 WHERE \"Code\"='focus_master';"`

## Regles metier a connaitre
Seance rejetee si duree nulle ou > 6 h (SessionsController.MaxSessionSeconds). Seuil de serie : 10 min/jour.
Une seule seance active par utilisateur. Le serveur est la source de verite du temps.
