#!/usr/bin/env bash
# Sauvegarde quotidienne. cron : 0 2 * * * /chemin/deploy/scripts/backup.sh
set -euo pipefail
cd "$(dirname "$0")/.."
DEST="${BACKUP_DIR:-./backups}"; mkdir -p "$DEST"
STAMP=$(date +%Y%m%d_%H%M%S)
docker compose exec -T db pg_dump -U study -d study | gzip > "$DEST/study_$STAMP.sql.gz"
# Copie sur NAS / disque externe : definir NAS_DIR
[ -n "${NAS_DIR:-}" ] && cp "$DEST/study_$STAMP.sql.gz" "$NAS_DIR/"
# Rotation : 14 jours
find "$DEST" -name 'study_*.sql.gz' -mtime +14 -delete
echo "Sauvegarde OK : study_$STAMP.sql.gz"
