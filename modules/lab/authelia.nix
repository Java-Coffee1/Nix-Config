# Scaffold for replacing Authentik with Authelia. NOT cut over yet:
# - routed at auth.jv.ax (not auth.javamurray.com) so Authentik keeps serving
#   the real domain until this is reviewed.
# - nothing else in this repo points at it yet (jellyfin LDAP, gitea/outline/
#   grafana OIDC, copyparty oauth2-proxy are all still wired to Authentik).
# - secrets below are declared but NOT populated — run, once:
#     agenix -e secrets/homelab-nixos-btw/authelia-jwt-secret.age
#     agenix -e secrets/homelab-nixos-btw/authelia-storage-encryption-key.age
#   (each just needs a long random string, e.g. `openssl rand -base64 64`)
# - one-time db setup on the host, same as gitea/outline:
#     sudo -u postgres createuser authelia-main
#     sudo -u postgres createdb -O authelia-main authelia_db
{ config, pkgs, ... }:

let
  cfg = config.services.authelia.instances.main;

  # Seeds users_database.yml on first deploy only (tmpfiles "C" never
  # overwrites an existing file) so the service has something to load.
  # Edit the real file at /homelab/authelia/users_database.yml afterwards —
  # generate real hashes with: authelia crypto hash generate argon2 --password 'yourpassword'
  usersDatabaseTemplate = pkgs.writeText "authelia-users-database.yml" ''
    users:
      example:
        disabled: true
        displayname: "Example User"
        password: "$argon2id$v=19$m=65536,t=3,p=4$2ohUAfh9yetl+utr4tLcCQ$AsXx0VlwjvNnCsa70u4HKZvFkC8Gwajr2pHGKcND/xs"
        email: example@javamurray.com
        groups:
          - admin
  '';
in
{
  age.secrets = {
    authelia-jwt-secret = {
      file = ../../secrets/homelab-nixos-btw/authelia-jwt-secret.age;
      owner = cfg.user;
    };
    authelia-storage-encryption-key = {
      file = ../../secrets/homelab-nixos-btw/authelia-storage-encryption-key.age;
      owner = cfg.user;
    };
  };

  services.authelia.instances.main = {
    enable = true;
    secrets.jwtSecretFile = config.age.secrets.authelia-jwt-secret.path;
    secrets.storageEncryptionKeyFile = config.age.secrets.authelia-storage-encryption-key.path;
    # No session secret: only needed for the redis session provider. The
    # default in-memory provider (fine for a single instance) doesn't use one.

    settings = {
      theme = "auto";
      log.level = "info";
      server.address = "tcp://127.0.0.1:9091/"; # Traefik handles TLS, same as every other app here

      access_control = {
        default_policy = "two_factor";
        rules = [
          # {
          #   domain = "jelly.javamurray.com";
          #   policy = "one_factor";
          # }
        ];
      };

      authentication_backend.file.path = "/homelab/authelia/users_database.yml";

      session.cookies = [
        {
          domain = "jv.ax";
          authelia_url = "https://auth.jv.ax";
          default_redirection_url = "https://jv.ax";
        }
      ];

      # Hand-made db, over the unix socket (peer auth) — same as gitea/outline.
      storage.postgres = {
        address = "unix:///run/postgresql";
        database = "authelia_db";
        username = "authelia-main";
        # Unused: the socket connection authenticates via Postgres peer auth
        # (OS user authelia-main == Postgres role authelia-main), so this
        # value is never checked. It's only here because the field is
        # mandatory in Authelia's config schema.
        password = "unused-peer-auth";
      };

      # Local unauthenticated relay (modules/lab/email-relay.nix), same as outline.
      notifier.smtp = {
        address = "smtp://127.0.0.1:2525";
        sender = "authelia@javamurray.com";
        disable_require_tls = true;
        disable_starttls = true;
      };
    };
  };

  systemd.services.authelia-main = {
    after = [ "postgresql.service" ];
    requires = [ "postgresql.service" ];
  };

  fileSystems."/var/lib/authelia-main" = {
    device = "/homelab/authelia";
    fsType = "none";
    options = [ "bind" ];
  };

  systemd.tmpfiles.settings."00-homelab"."/homelab/authelia".d = {
    user = cfg.user;
    group = cfg.group;
    mode = "700";
  };

  systemd.tmpfiles.rules = [
    "C /homelab/authelia/users_database.yml 0600 ${cfg.user} ${cfg.group} - ${usersDatabaseTemplate}"
  ];

  services.traefik.dynamicConfigOptions.http = {
    middlewares.middlewares-authelia.forwardAuth = {
      address = "http://127.0.0.1:9091/api/verify?rd=https%3A%2F%2Fauth.jv.ax%2F";
      trustForwardHeader = true;
      authResponseHeaders = [
        "Remote-User"
        "Remote-Groups"
        "Remote-Name"
        "Remote-Email"
      ];
    };

    routers.authelia = {
      rule = "Host(`auth.jv.ax`)";
      entryPoints = [ "https-web" ];
      service = "authelia";
      tls.certResolver = "letsencrypt";
    };

    services.authelia.loadBalancer.servers = [ { url = "http://127.0.0.1:9091"; } ];
  };
}
