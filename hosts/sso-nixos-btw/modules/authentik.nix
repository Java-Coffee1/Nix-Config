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
    # The homelab box already runs a relay (modules/lab/email-relay.nix) that
    # handles TLS/auth to mail.jv.ax and has this host (10.10.1.150)
    # pre-whitelisted in mynetworks -- same relay Outline sends through.
    # Simpler than fighting msmtpd's own TLS config for a second time.
    AUTHENTIK_EMAIL__HOST = "10.10.1.170";
    AUTHENTIK_EMAIL__PORT = "2525";
    AUTHENTIK_EMAIL__FROM = "noreply@javamurray.com";

    AUTHENTIK_LOG_LEVEL = "info";
    AUTHENTIK_ERROR_REPORTING__ENABLED = "true";
  };
  commonSecretEnvFiles = [
    config.age.secrets.authentik-docker-secret-key.path
    config.age.secrets.authentik-docker-postgres-password.path
    config.age.secrets.authentik-docker-redis-password.path
  ];

  commonExtraOptions = [ "--network=${dockerNet}" ];
in
{
  age.secrets = {
    authentik-docker-secret-key.file = ../../../secrets/sso-nixos-btw/authentik-docker-secret-key.age;
    authentik-docker-postgres-password.file = ../../../secrets/sso-nixos-btw/authentik-docker-postgres-password.age;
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
    environment = commonEnv;
    environmentFiles = commonSecretEnvFiles;
    volumes = [
      "${dataDir}:/data"
      "${templatesDir}:/templates"
    ];
    ports = [ "9000:9000" ];
    extraOptions = commonExtraOptions;
  };
  networking.firewall.allowedTCPPorts = [ 9000 ];

  virtualisation.oci-containers.containers.authentik_worker = {
    image = "ghcr.io/goauthentik/server:2026.11";
    pull = "always";
    cmd = [ "worker" ];
    environment = commonEnv;
    environmentFiles = commonSecretEnvFiles;
    volumes = [
      "${dataDir}:/data"
      "${templatesDir}:/templates"
    ];
    extraOptions = commonExtraOptions;
  };

  systemd.services."docker-authentik_server" = {
    after = [
      "docker-network-authentik.service"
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
      "postgresql.service"
      "redis.service"
    ];
    requires = [
      "docker-network-authentik.service"
      "postgresql.service"
      "redis.service"
    ];
  };

  systemd.tmpfiles.settings."00-authentik-docker" = {
    "${dataDir}".d = {
      user = "1000";
      group = "1000";
      mode = "750";
    };
    "${templatesDir}".d = {
      user = "1000";
      group = "1000";
      mode = "750";
    };
  };
}
