#!/usr/bin/env bash
set -euo pipefail

SSH_KEY="${SSH_KEY:?set SSH_KEY}"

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

mkdir -p "$STAGING_DIR"

dump_dir="$(mktemp -d)"
known_hosts="$(mktemp)"
trap 'rm -rf "$dump_dir"; rm -f "$known_hosts"' EXIT

log "Dumping entire Postgres cluster"
pg_dumpall --host="$PG_HOST" --username="$PG_USER" \
  --clean --file="$dump_dir/postgres-all.sql"

timestamp="$(date -u '+%Y%m%d-%H%M%S')"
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
