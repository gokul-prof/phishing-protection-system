#!/usr/bin/env bash
set -euo pipefail

CONTAINER_NAME="${CONTAINER_NAME:-phishing_mysql}"
DB_NAME="${MYSQL_DATABASE:-phishing_protection}"
DB_USER="${MYSQL_USER:-phishing_app}"
BACKUP_DIR="${BACKUP_DIR:-./backups}"

if [[ -z "${MYSQL_PASSWORD:-}" ]]; then
  echo "Error: export MYSQL_PASSWORD before running backup." >&2
  exit 1
fi

mkdir -p "$BACKUP_DIR"
OUT_FILE="${BACKUP_DIR}/${DB_NAME}_$(date +%Y%m%d_%H%M%S).sql"

docker exec -e MYSQL_PWD="$MYSQL_PASSWORD" "$CONTAINER_NAME" \
  mysqldump -u "$DB_USER" --single-transaction --routines --triggers "$DB_NAME" > "$OUT_FILE"

echo "Backup saved to $OUT_FILE"
