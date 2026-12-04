#!/usr/bin/env bash
set -euo pipefail

SSH_KEY="${SSH_KEY:?set SSH_KEY}"
HEALTHCHECK_URL="${HEALTHCHECK_URL:?set HEALTHCHECK_URL}"
DISCORD_WEBHOOK_URL="${DISCORD_WEBHOOK_URL:?set DISCORD_WEBHOOK_URL}"

BASE_DIR="/homelab/stalwart"
SUB_DIRS=(etc data logs)
STAGING_DIR="/homelab/backup-staging/stalwart"

PG_HOST="/run/postgresql"
PG_USER="postgres"
REMOTE_USER="javi"
REMOTE_HOST="ssh.javamurray.com"
REMOTE_PORT="2600"
REMOTE_DIR="/homelab/nfs/data-dumpster/backups/stalwart-backups"
REMOTE_HOST_KEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPI8z4PxR0H1riEhLwyBSfrbtb6mvTEhrEZkb5W+AJRd"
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

mkdir -p "$STAGING_DIR"

dump_dir="$(mktemp -d)"
known_hosts="$(mktemp)"
db_size="unavailable"
notify() {
  local status=$?
  if [ "$status" -eq 0 ]; then
    curl -fsS --max-time 10 -o /dev/null "$HEALTHCHECK_URL" || true
    send_discord "Stalwart backup completed: ${archive:-unknown} (mail-data db: $db_size)"
  else
    curl -fsS --max-time 10 -o /dev/null "$HEALTHCHECK_URL/fail" || true
    send_discord "@everyone Stalwart backup FAILED (exit $status) (mail-data db: $db_size)"
  fi
  rm -rf "$dump_dir"
  rm -f "$known_hosts"
}
trap notify EXIT

log "Checking mail-data database size"
db_size="$(psql --host="$PG_HOST" --username="$PG_USER" -d mail-data -tAc \
  "SELECT pg_size_pretty(pg_database_size('mail-data'));" | xargs)"
log "mail-data database size: $db_size"

log "Dumping entire Postgres cluster"
pg_dumpall --host="$PG_HOST" --username="$PG_USER" \
  --clean --file="$dump_dir/postgres-all.sql"

timestamp="$(TZ="America/Vancouver" date '+%Y-%m-%d-%H:%M:%S')"
archive="$STAGING_DIR/stalwart-$timestamp.tar.gz"
tmp_archive="$archive.tmp"

log "Archiving ${SUB_DIRS[*]} (under $BASE_DIR) plus the Postgres dump -> $archive"
tar -czf "$tmp_archive" -C "$BASE_DIR" "${SUB_DIRS[@]}" -C "$dump_dir" postgres-all.sql
mv "$tmp_archive" "$archive"

echo "[$REMOTE_HOST]:$REMOTE_PORT $REMOTE_HOST_KEY" > "$known_hosts"

ssh_opts=(-i "$SSH_KEY" -p "$REMOTE_PORT" -o UserKnownHostsFile="$known_hosts" -o StrictHostKeyChecking=yes)

log "Ensuring remote directory $REMOTE_DIR exists on $REMOTE_HOST"
# shellcheck disable=SC2029 # REMOTE_DIR is ours, meant to expand client-side
ssh "${ssh_opts[@]}" "$REMOTE_USER@$REMOTE_HOST" "mkdir -p '$REMOTE_DIR'"

log "Sending $archive to $REMOTE_USER@$REMOTE_HOST:$REMOTE_DIR via scp"
scp -i "$SSH_KEY" -P "$REMOTE_PORT" -o UserKnownHostsFile="$known_hosts" -o StrictHostKeyChecking=yes \
  "$archive" "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DIR/"

log "Pruning local staging archives older than $RETENTION_DAYS days"
find "$STAGING_DIR" -maxdepth 1 -name 'stalwart-*.tar.gz' -mtime "+$RETENTION_DAYS" -print -delete

log "Pruning remote archives older than $RETENTION_DAYS days"
# shellcheck disable=SC2029 # REMOTE_DIR/RETENTION_DAYS are ours, meant to expand client-side
ssh "${ssh_opts[@]}" "$REMOTE_USER@$REMOTE_HOST" \
  "find '$REMOTE_DIR' -maxdepth 1 -name 'stalwart-*.tar.gz' -mtime +$RETENTION_DAYS -print -delete"

log "Backup complete: $archive"
