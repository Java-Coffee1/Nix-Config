#!/usr/bin/env bash
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
  echo "run as root: sudo outline-restore" >&2
  exit 1
fi

DATA_DIR="/homelab/outline"
SUB_DIRS=(data)
BACKUP_DIR="/homelab/nfs/data-dumpster/backups/outline-backups"
STAGING_DIR="/homelab/backup-staging/outline"

PG_HOST="/run/postgresql"
PG_USER="postgres"
PG_DB="outline_db"

log() {
  printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$*" >&2
}

log "Listing backups in $BACKUP_DIR"
mapfile -t backups < <(find "$BACKUP_DIR" -maxdepth 1 -name 'outline-*.tar.gz' -printf '%f\n' | sort)

if [[ ${#backups[@]} -eq 0 ]]; then
  echo "No backups found in $BACKUP_DIR" >&2
  exit 1
fi

PS3="Restore which backup? "
select chosen in "${backups[@]}"; do
  [[ -n "$chosen" ]] && break
  echo "Invalid choice, try again." >&2
done

read -rp "This stops outline and replaces $PG_DB's contents with '$chosen'. Other databases on this Postgres instance (Immich, Gitea, etc.) are untouched. Type 'yes' to continue: " confirm
[[ "$confirm" == "yes" ]] || { echo "Aborted." >&2; exit 1; }

mkdir -p "$STAGING_DIR"
work_dir="$(mktemp -d -p "$STAGING_DIR")"
trap 'rm -rf "$work_dir"' EXIT

extract_dir="$work_dir/extracted"
mkdir -p "$extract_dir"
log "Extracting $chosen"
tar -xzf "$BACKUP_DIR/$chosen" -C "$extract_dir"

for d in "${SUB_DIRS[@]}" outline_db.dump; do
  if [[ ! -e "$extract_dir/$d" ]]; then
    echo "Extracted archive is missing '$d' -- aborting before touching any live service." >&2
    exit 1
  fi
done

log "Stopping outline"
systemctl stop outline.service

log "Swapping in ${SUB_DIRS[*]} under $DATA_DIR"
mkdir -p "$DATA_DIR"
for d in "${SUB_DIRS[@]}"; do
  rm -rf "${DATA_DIR:?}/$d"
  mv "$extract_dir/$d" "$DATA_DIR/$d"
done

log "Restoring $PG_DB from dump (--clean --if-exists: only objects inside $PG_DB are touched, nothing else on this cluster)"
pg_restore --host="$PG_HOST" --username="$PG_USER" -d "$PG_DB" \
  --clean --if-exists "$extract_dir/outline_db.dump"

log "Starting outline"
systemctl start outline.service

log "Restore complete: $chosen"
