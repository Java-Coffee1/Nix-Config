#!/usr/bin/env bash
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
  echo "run as root: sudo email-restore" >&2
  exit 1
fi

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

log() {
  printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$*" >&2
}

mkdir -p "$STAGING_DIR"
known_hosts="$(mktemp)"
work_dir="$(mktemp -d -p "$STAGING_DIR")"
trap 'rm -f "$known_hosts"; rm -rf "$work_dir"' EXIT
echo "[$REMOTE_HOST]:$REMOTE_PORT $REMOTE_HOST_KEY" > "$known_hosts"

ssh_opts=(-i "$SSH_KEY" -p "$REMOTE_PORT" -o UserKnownHostsFile="$known_hosts" -o StrictHostKeyChecking=yes)

log "Listing backups on $REMOTE_USER@$REMOTE_HOST:$REMOTE_DIR"
# shellcheck disable=SC2029 # REMOTE_DIR is ours, meant to expand client-side
mapfile -t backups < <(ssh "${ssh_opts[@]}" "$REMOTE_USER@$REMOTE_HOST" \
  "find '$REMOTE_DIR' -maxdepth 1 -name 'stalwart-*.tar.gz' -printf '%f\n' | sort")

if [[ ${#backups[@]} -eq 0 ]]; then
  echo "No backups found in $REMOTE_USER@$REMOTE_HOST:$REMOTE_DIR" >&2
  exit 1
fi

PS3="Restore which backup? "
select chosen in "${backups[@]}"; do
  [[ -n "$chosen" ]] && break
  echo "Invalid choice, try again." >&2
done

read -rp "This stops stalwart/bulwark/postgres and overwrites live data with '$chosen'. Type 'yes' to continue: " confirm
[[ "$confirm" == "yes" ]] || { echo "Aborted." >&2; exit 1; }

archive="$work_dir/$chosen"
log "Fetching $chosen"
scp -i "$SSH_KEY" -P "$REMOTE_PORT" -o UserKnownHostsFile="$known_hosts" -o StrictHostKeyChecking=yes \
  "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DIR/$chosen" "$archive"

extract_dir="$work_dir/extracted"
mkdir -p "$extract_dir"
tar -xzf "$archive" -C "$extract_dir"

for d in "${SUB_DIRS[@]}" postgres-all.sql; do
  if [[ ! -e "$extract_dir/$d" ]]; then
    echo "Extracted archive is missing '$d' -- aborting before touching any live service." >&2
    exit 1
  fi
done

log "Stopping bulwark, stalwart, postgresql"
systemctl stop docker-bulwark.service
systemctl stop docker-stalwart.service
systemctl stop postgresql.service

log "Swapping in ${SUB_DIRS[*]} under $BASE_DIR"
mkdir -p "${BASE_DIR:?}"
for d in "${SUB_DIRS[@]}"; do
  rm -rf "${BASE_DIR:?}/$d"
  mv "$extract_dir/$d" "$BASE_DIR/$d"
done

log "Starting postgresql"
systemctl start postgresql.service
for _ in $(seq 1 30); do
  pg_isready --host="$PG_HOST" --username="$PG_USER" >/dev/null 2>&1 && break
  sleep 1
done


log "Restoring entire Postgres cluster from dump"
psql --host="$PG_HOST" --username="$PG_USER" --dbname=postgres --file="$extract_dir/postgres-all.sql"

log "Starting stalwart, bulwark"
systemctl start docker-stalwart.service
systemctl start docker-bulwark.service

log "Restore complete: $chosen"
