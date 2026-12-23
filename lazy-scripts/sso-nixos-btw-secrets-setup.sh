#!/usr/bin/env bash
# One-time agenix setup for sso-nixos-btw - see the comment block at the top
# of hosts/sso-nixos-btw/modules/authentik.nix.
#
# This only touches agenix: adds the host's key, rekeys, and
# generates/encrypts the four secrets. It does NOT ssh into the host or run
# anything there - after this finishes, log in yourself and run the ALTER
# ROLE command this script prints out (database ownership is already
# declarative, see ensureDBOwnership in modules/postgress.nix).
#
# Disposable - delete it once it's run successfully.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

# --- fill this in with the new host's real ssh host public key -------------
#   ssh-keyscan -t ed25519 10.10.1.106
# or, once you've ssh'd into the host yourself:
#   cat /etc/ssh/ssh_host_ed25519_key.pub
HOST_SSH_KEY="REPLACE_ME"

RULES="secrets/agenix-rules.nix"

if [ "$HOST_SSH_KEY" = "REPLACE_ME" ]; then
  echo "error: set HOST_SSH_KEY at the top of this script first." >&2
  exit 1
fi

echo "==> adding the host key to $RULES"
if grep -q "hostkey-sso" "$RULES"; then
  echo "    already present, skipping"
else
  awk -v line="  hostkey-sso = \"${HOST_SSH_KEY}\";" \
    '/^in$/ { print line } { print }' "$RULES" > "$RULES.new"
  mv "$RULES.new" "$RULES"
  sed -i '/^  "sso-nixos-btw\//s/\.publicKeys = \[ javi \];/.publicKeys = [ javi hostkey-sso ];/' "$RULES"
  nix-instantiate --parse "$RULES" > /dev/null
fi

echo "==> rekeying existing secrets for the new recipient"
agenix -r

gen_secret() {
  local path="$1"
  echo "==> generating $path"
  openssl rand -base64 48 | tr -d '\n' | agenix -e "$path"
}

gen_secret secrets/sso-nixos-btw/authentik-docker-secret-key.age
gen_secret secrets/sso-nixos-btw/authentik-docker-redis-password.age

PG_PASSWORD="$(openssl rand -base64 32 | tr -d '\n')"
echo "==> encrypting the generated postgres password"
printf '%s' "$PG_PASSWORD" | agenix -e secrets/sso-nixos-btw/authentik-docker-postgres-password.age

echo "==> msmtpd relay password - noreply@javamurray.com's real mailbox password"
read -rs -p "Password: " SMTP_PASSWORD
echo
printf 'SMTP_PASSWORD=%s\n' "$SMTP_PASSWORD" | agenix -e secrets/sso-nixos-btw/msmtpd-smtp-password.age

echo
echo "==> done. On the host itself, run:"
echo "      sudo -u postgres psql -c \"ALTER ROLE authentik WITH PASSWORD '${PG_PASSWORD}';\""
echo "    then nixos-rebuild switch to pick everything else up."
