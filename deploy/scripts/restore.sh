#!/usr/bin/env bash
# Usage : ./restore.sh backups/study_YYYYMMDD_HHMMSS.sql.gz
set -euo pipefail
cd "$(dirname "$0")/.."
FILE="${1:?fichier de sauvegarde}"
docker compose exec -T db psql -U study -d postgres -c 'DROP DATABASE IF EXISTS study;' -c 'CREATE DATABASE study;'
gunzip -c "$FILE" | docker compose exec -T db psql -U study -d study
echo "Restauration terminee."
