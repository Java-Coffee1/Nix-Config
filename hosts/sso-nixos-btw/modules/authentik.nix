# Dedicated host for Authentik, running the upstream images directly via
# Docker (ghcr.io/goauthentik/server) instead of the authentik-nix flake
# module used by modules/lab/authentik.nix on homelab-nixos-btw. Postgres and
# Redis are still native NixOS services (modules/postgress.nix,
# modules/redis.nix), same as every other app in this repo - just reached
# over a docker bridge instead of a unix socket, since the container
# boundary rules out peer auth.
#
# Not wired into homelab's Traefik yet - that means repointing
# modules/lab/traefik-config's authentik service at this host's IP
# (10.10.1.106:9000) and retiring modules/lab/authentik.nix, which is a
# separate, deliberate cutover step once this is confirmed working.
#
# One-time setup, after first boot (see the install comment at the bottom of
# default.nix for getting this host installed in the first place):
#   sudo -u postgres psql -c "ALTER ROLE authentik WITH PASSWORD '...';"
#   sudo -u postgres psql -c "ALTER DATABASE authentik_db OWNER TO authentik;"
#   agenix -e secrets/sso-nixos-btw/authentik-docker-secret-key.age        # any long random string
#   agenix -e secrets/sso-nixos-btw/authentik-docker-postgres-password.age # SAME password as the ALTER ROLE above
#   agenix -e secrets/sso-nixos-btw/authentik-docker-redis-password.age    # any long random string
#   agenix -e secrets/sso-nixos-btw/msmtpd-smtp-password.age               # one line: SMTP_PASSWORD=<noreply@javamurray.com's real mailbox password>
{ config, pkgs, ... }:

let
  dockerNet = "authentik-net";
  dockerNetSubnet = "172.30.0.0/24";
  dockerNetGateway = "172.30.0.1";
  dockerNetBridgeIfName = "br-authentik";

  dataDir = "/homelab/authentik-docker/data";
  templatesDir = "/homelab/authentik-docker/templates";

  commonEnv = {
    AUTHENTIK_REDIS__HOST = dockerNetGateway;
    AUTHENTIK_REDIS__PORT = "6379";

    AUTHENTIK_POSTGRESQL__HOST = dockerNetGateway;
    AUTHENTIK_POSTGRESQL__PORT = "5432";
    AUTHENTIK_POSTGRESQL__NAME = "authentik_db";
    AUTHENTIK_POSTGRESQL__USER = "authentik";

    # Local, unauthenticated-on-this-leg relay sidecar (msmtpd container,
    # below) - it does the real authenticated TLS hop to mail.jv.ax.
    AUTHENTIK_EMAIL__HOST = "msmtpd";
    AUTHENTIK_EMAIL__PORT = "2500";
    AUTHENTIK_EMAIL__FROM = "noreply@javamurray.com";

    AUTHENTIK_LOG_LEVEL = "info";
    AUTHENTIK_ERROR_REPORTING__ENABLED = "true";
  };

  commonSecretEnv = {
    AUTHENTIK_SECRET_KEY = "file://${config.age.secrets.authentik-docker-secret-key.path}";
    AUTHENTIK_POSTGRESQL__PASSWORD = "file://${config.age.secrets.authentik-docker-postgres-password.path}";
    AUTHENTIK_REDIS__PASSWORD = "file://${config.age.secrets.authentik-docker-redis-password.path}";
  };

  commonExtraOptions = [ "--network=${dockerNet}" ];
in
{
  age.secrets = {
    authentik-docker-secret-key.file = ../../../secrets/authentik-nixos-btw/authentik-docker-secret-key.age;
    authentik-docker-postgres-password.file = ../../../secrets/authentik-nixos-btw/authentik-docker-postgres-password.age;
    msmtpd-smtp-password.file = ../../../secrets/authentik-nixos-btw/msmtpd-smtp-password.age;
  };

  virtualisation.docker.enable = true;
  virtualisation.oci-containers.backend = "docker";

  systemd.services.docker-network-authentik = {
    description = "Create the ${dockerNet} docker network";
    after = [ "docker.service" ];
    requires = [ "docker.service" ];
    wantedBy = [ "multi-user.target" ];
    path = [ pkgs.docker ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      docker network inspect ${dockerNet} >/dev/null 2>&1 || \
        docker network create \
          --subnet=${dockerNetSubnet} \
          --opt com.docker.network.bridge.name=${dockerNetBridgeIfName} \
          ${dockerNet}
    '';
  };

  virtualisation.oci-containers.containers.authentik_server = {
    image = "ghcr.io/goauthentik/server:2026.11";
    pull = "always";
    cmd = [ "server" ];
    environment = commonEnv // commonSecretEnv;
    volumes = [
      "${dataDir}:/data"
      "${templatesDir}:/templates"
    ];
    # LAN-reachable on purpose, not loopback-only: once cut over, homelab's
    # Traefik (10.10.1.170) needs to reach this over the LAN, not just this
    # host's own loopback.
    ports = [ "9000:9000" ];
    extraOptions = commonExtraOptions;
  };

  virtualisation.oci-containers.containers.authentik_worker = {
    image = "ghcr.io/goauthentik/server:2026.11";
    pull = "always";
    cmd = [ "worker" ];
    environment = commonEnv // commonSecretEnv;
    volumes = [
      "${dataDir}:/data"
      "${templatesDir}:/templates"
    ];
    extraOptions = commonExtraOptions;
  };

  virtualisation.oci-containers.containers.msmtpd = {
    image = "crazymax/msmtpd:latest";
    pull = "always";
    environment = {
      SMTP_HOST = "mail.jv.ax";
      SMTP_PORT = "465";
      SMTP_TLS = "true";
      SMTP_USER = "noreply@javamurray.com";
    };
    environmentFiles = [ config.age.secrets.msmtpd-smtp-password.path ];
    extraOptions = commonExtraOptions;
  };

  systemd.services."docker-authentik_server" = {
    after = [
      "docker-network-authentik.service"
      "docker-msmtpd.service"
      "postgresql.service"
      "redis.service"
    ];
    requires = [
      "docker-network-authentik.service"
      "postgresql.service"
      "redis.service"
    ];
  };

  systemd.services."docker-authentik_worker" = {
    after = [
      "docker-network-authentik.service"
      "docker-msmtpd.service"
      "postgresql.service"
      "redis.service"
    ];
    requires = [
      "docker-network-authentik.service"
      "postgresql.service"
      "redis.service"
    ];
  };

  systemd.services."docker-msmtpd" = {
    after = [ "docker-network-authentik.service" ];
    requires = [ "docker-network-authentik.service" ];
  };

  systemd.tmpfiles.settings."00-authentik-docker" = {
    "${dataDir}".d = {
      user = "root";
      group = "root";
      mode = "750";
    };
    "${templatesDir}".d = {
      user = "root";
      group = "root";
      mode = "750";
    };
  };
}
