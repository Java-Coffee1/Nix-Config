#!/usr/bin/env bash
set -euo pipefail

DISCORD_WEBHOOK_URL="${DISCORD_WEBHOOK_URL:?set DISCORD_WEBHOOK_URL}"

DOCKER_DIR="/homelab/authentik-docker"
SUB_DIRS=(data templates)
BACKUP_DIR="/homelab/nfs/data-dumpster/backups/authentik-backups"

PG_HOST="/run/postgresql"
PG_USER="postgres"
RETENTION_DAYS=14

log() {
  printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$*" >&2
}

send_discord() {
  local message="$1"
  message="${message//\\/\\\\}"
  message="${message//\"/\\\"}"
  curl -sS -H "Content-Type: application/json" -X POST \
    -d "{\"content\":\"$message\"}" \
    "$DISCORD_WEBHOOK_URL" >/dev/null || true
}

mkdir -p "$BACKUP_DIR"

dump_dir="$(mktemp -d)"
db_size="unavailable"
notify() {
  local status=$?
  if [ "$status" -eq 0 ]; then
    send_discord "Authentik backup completed: ${archive:-unknown} (authentik_db: $db_size)"
  else
    send_discord "@everyone Authentik backup FAILED (exit $status) (authentik_db: $db_size)"
  fi
  rm -rf "$dump_dir"
}
trap notify EXIT

log "Checking authentik_db database size"
db_size="$(psql --host="$PG_HOST" --username="$PG_USER" -d authentik_db -tAc \
  "SELECT pg_size_pretty(pg_database_size('authentik_db'));" | xargs)"
log "authentik_db database size: $db_size"

log "Dumping entire Postgres cluster"
pg_dumpall --host="$PG_HOST" --username="$PG_USER" \
  --clean --file="$dump_dir/postgres-all.sql"

timestamp="$(TZ="America/Vancouver" date '+%Y-%m-%d-%H:%M:%S')"
archive="$BACKUP_DIR/authentik-$timestamp.tar.gz"
tmp_archive="$archive.tmp"

log "Archiving ${SUB_DIRS[*]} (under $DOCKER_DIR) plus the Postgres dump -> $archive"
tar -czf "$tmp_archive" -C "$DOCKER_DIR" "${SUB_DIRS[@]}" -C "$dump_dir" postgres-all.sql
mv "$tmp_archive" "$archive"

log "Pruning backups older than $RETENTION_DAYS days"
find "$BACKUP_DIR" -maxdepth 1 -name 'authentik-*.tar.gz' -mtime "+$RETENTION_DAYS" -print -delete

log "Backup complete: $archive"
