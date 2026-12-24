#!/usr/bin/env bash
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
  echo "run as root: sudo auth-restore" >&2
  exit 1
fi

DOCKER_DIR="/homelab/authentik-docker"
SUB_DIRS=(data templates)
BACKUP_DIR="/homelab/nfs/data-dumpster/backups/authentik-backups"
STAGING_DIR="/homelab/backup-staging/authentik"
PG_HOST="/run/postgresql"
PG_USER="postgres"

log() {
  printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$*" >&2
}

log "Listing backups in $BACKUP_DIR"
mapfile -t backups < <(find "$BACKUP_DIR" -maxdepth 1 -name 'authentik-*.tar.gz' -printf '%f\n' | sort)

if [[ ${#backups[@]} -eq 0 ]]; then
  echo "No backups found in $BACKUP_DIR" >&2
  exit 1
fi

PS3="Restore which backup? "
select chosen in "${backups[@]}"; do
  [[ -n "$chosen" ]] && break
  echo "Invalid choice, try again." >&2
done

read -rp "This stops authentik/postgres and overwrites live data with '$chosen'. Type 'yes' to continue: " confirm
[[ "$confirm" == "yes" ]] || { echo "Aborted." >&2; exit 1; }

mkdir -p "$STAGING_DIR"
work_dir="$(mktemp -d -p "$STAGING_DIR")"
trap 'rm -rf "$work_dir"' EXIT

extract_dir="$work_dir/extracted"
mkdir -p "$extract_dir"
log "Extracting $chosen"
tar -xzf "$BACKUP_DIR/$chosen" -C "$extract_dir"

for d in "${SUB_DIRS[@]}" postgres-all.sql; do
  if [[ ! -e "$extract_dir/$d" ]]; then
    echo "Extracted archive is missing '$d' -- aborting before touching any live service." >&2
    exit 1
  fi
done

log "Stopping authentik server/worker, postgresql"
systemctl stop docker-authentik_server.service docker-authentik_worker.service
systemctl stop postgresql.service

log "Swapping in ${SUB_DIRS[*]} under $DOCKER_DIR"
mkdir -p "$DOCKER_DIR"
for d in "${SUB_DIRS[@]}"; do
  rm -rf "${DOCKER_DIR:?}/$d"
  mv "$extract_dir/$d" "$DOCKER_DIR/$d"
done

log "Starting postgresql"
systemctl start postgresql.service
for _ in $(seq 1 30); do
  pg_isready --host="$PG_HOST" --username="$PG_USER" >/dev/null 2>&1 && break
  sleep 1
done

log "Restoring entire Postgres cluster from dump"
psql --host="$PG_HOST" --username="$PG_USER" --dbname=postgres --file="$extract_dir/postgres-all.sql"

log "Starting authentik server, worker"
systemctl start docker-authentik_server.service docker-authentik_worker.service

log "Restore complete: $chosen"
