#!/usr/bin/env bash
set -euo pipefail

DISCORD_WEBHOOK_URL="${DISCORD_WEBHOOK_URL:?set DISCORD_WEBHOOK_URL}"

DATA_DIR="/homelab/outline"
SUB_DIRS=(data)
BACKUP_DIR="/homelab/nfs/data-dumpster/backups/outline-backups"

# This Postgres cluster is shared with Immich, Gitea, etc. (see
# modules/lab/postgress.nix) -- dump only outline_db in custom format so a
# restore can target just this database without touching anyone else's data.
PG_HOST="/run/postgresql"
PG_USER="postgres"
PG_DB="outline_db"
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
    send_discord "Outline backup completed: ${archive:-unknown} ($PG_DB: $db_size)"
  else
    send_discord "@everyone Outline backup FAILED (exit $status) ($PG_DB: $db_size)"
  fi
  rm -rf "$dump_dir"
}
trap notify EXIT

log "Checking $PG_DB database size"
db_size="$(psql --host="$PG_HOST" --username="$PG_USER" -d "$PG_DB" -tAc \
  "SELECT pg_size_pretty(pg_database_size('$PG_DB'));" | xargs)"
log "$PG_DB database size: $db_size"

log "Dumping $PG_DB (custom format, this database only)"
pg_dump --host="$PG_HOST" --username="$PG_USER" -d "$PG_DB" \
  --format=custom --file="$dump_dir/outline_db.dump"

timestamp="$(TZ="America/Vancouver" date '+%Y-%m-%d-%H:%M:%S')"
archive="$BACKUP_DIR/outline-$timestamp.tar.gz"
tmp_archive="$archive.tmp"

log "Archiving ${SUB_DIRS[*]} (under $DATA_DIR) plus the Postgres dump -> $archive"
tar -czf "$tmp_archive" -C "$DATA_DIR" "${SUB_DIRS[@]}" -C "$dump_dir" outline_db.dump
mv "$tmp_archive" "$archive"

log "Pruning backups older than $RETENTION_DAYS days"
find "$BACKUP_DIR" -maxdepth 1 -name 'outline-*.tar.gz' -mtime "+$RETENTION_DAYS" -print -delete

log "Backup complete: $archive"
