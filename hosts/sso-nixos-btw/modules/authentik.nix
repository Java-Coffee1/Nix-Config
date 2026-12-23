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
    AUTHENTIK_EMAIL__HOST = "msmtpd";
    AUTHENTIK_EMAIL__PORT = "2500";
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
    msmtpd-smtp-password.file = ../../../secrets/sso-nixos-btw/msmtpd-smtp-password.age;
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
