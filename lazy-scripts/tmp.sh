#!/usr/bin/env bash
# One-time bootstrap for the authentik-nixos-btw secrets - see the comment
# block at the top of hosts/authentik-nixos-btw/modules/authentik.nix.
# Run this AFTER the host has been installed, is reachable over ssh, and has
# been nixos-rebuild switch'd at least once (so the "authentik" postgres
# role already exists for the ALTER ROLE step below to find).
#
# Disposable - delete it once it's run successfully.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

# --- fill this in with the new host's real ssh host public key -------------
#   ssh-keyscan -t ed25519 10.10.1.106
# or, once you've ssh'd in once yourself:
#   cat /etc/ssh/ssh_host_ed25519_key.pub
HOST_SSH_KEY="REPLACE_ME"

HOST="javi@10.10.1.106"
RULES="secrets/agenix-rules.nix"

if [ "$HOST_SSH_KEY" = "REPLACE_ME" ]; then
  echo "error: set HOST_SSH_KEY at the top of this script first." >&2
  exit 1
fi

echo "==> adding the host key to $RULES"
if grep -q "hostkey-authentik" "$RULES"; then
  echo "    already present, skipping"
else
  awk -v line="  hostkey-authentik = \"${HOST_SSH_KEY}\";" \
    '/^in$/ { print line } { print }' "$RULES" > "$RULES.new"
  mv "$RULES.new" "$RULES"
  sed -i 's/\.publicKeys = \[ javi \];/.publicKeys = [ javi hostkey-authentik ];/' "$RULES"
  nix-instantiate --parse "$RULES" > /dev/null
fi

echo "==> rekeying existing secrets for the new recipient"
agenix -r

gen_secret() {
  local path="$1"
  echo "==> generating $path"
  openssl rand -base64 48 | tr -d '\n' | agenix -e "$path"
}

gen_secret secrets/authentik-nixos-btw/authentik-docker-secret-key.age
gen_secret secrets/authentik-nixos-btw/authentik-docker-redis-password.age

PG_PASSWORD="$(openssl rand -base64 32 | tr -d '\n')"
echo "==> encrypting the generated postgres password"
printf '%s' "$PG_PASSWORD" | agenix -e secrets/authentik-nixos-btw/authentik-docker-postgres-password.age

echo "==> setting that same password on $HOST and handing it authentik_db"
ssh -t "$HOST" "sudo -u postgres psql -c \"ALTER ROLE authentik WITH PASSWORD '${PG_PASSWORD}';\" -c \"ALTER DATABASE authentik_db OWNER TO authentik;\""

echo "==> msmtpd relay password - noreply@javamurray.com's real mailbox password"
read -rs -p "Password: " SMTP_PASSWORD
echo
printf 'SMTP_PASSWORD=%s\n' "$SMTP_PASSWORD" | agenix -e secrets/authentik-nixos-btw/msmtpd-smtp-password.age

echo "==> done. nixos-rebuild switch the host to pick it all up."
