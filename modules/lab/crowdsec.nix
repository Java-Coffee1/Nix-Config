{
  config,
  lib,
  pkgs,
  ...
}:

let
  # https://github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin
  # vendored as a Traefik "local" plugin (not fetched from the plugin
  # catalog) so the build doesn't need network access to Traefik Pilot.
  traefikCrowdsecPluginModule = "github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin";
  # key under experimental.localPlugins - referenced as `plugin.<alias>` in
  # the middleware definition in traefik-config/middlewares.nix.
  traefikCrowdsecPluginAlias = "crowdsec-bouncer";
  traefikCrowdsecPlugin = pkgs.fetchFromGitHub {
    owner = "maxlerebourg";
    repo = "crowdsec-bouncer-traefik-plugin";
    rev = "v1.8.5";
    sha256 = "05b4xja3998kd1073zysl2bsdwbif6ndf9w55xipsmhgi50f46v8";
  };
in
{
  # Traefik access log for crowdsec to read
  systemd.services.traefik.serviceConfig.LogsDirectory = "traefik";
  services.traefik.staticConfigOptions.accessLog.filePath = "/var/log/traefik/access.log";
  services.logrotate.settings."/var/log/traefik/access.log" = {
    frequency = "daily";
    rotate = 7;
    postrotate = "systemctl kill -s USR1 traefik.service"; # makes traefik reopen the file
  };

  services.crowdsec = {
    enable = true;

    hub.collections = [
      "crowdsecurity/linux" # base parsers, traefik logs are ignored without it
      "crowdsecurity/traefik"
    ];
    hub.parsers = [ "crowdsecurity/whitelists" ]; # never ban LAN IPs

    localConfig.acquisitions = [
      {
        filenames = [ "/var/log/traefik/access.log" ];
        labels.type = "traefik";
      }
    ];

    settings.general.api.server.enable = true;
    settings.lapi.credentialsFile = "/var/lib/crowdsec/state/lapi.yaml";
  };

  # drops banned IPs at the firewall, before they reach Traefik
  services.crowdsec-firewall-bouncer.enable = true;

  # nixpkgs bug: the bouncer can't register itself without these three
  environment.etc."crowdsec/config.yaml".source =
    (pkgs.formats.yaml { }).generate "crowdsec.yaml"
      config.services.crowdsec.settings.general;
  systemd.services.crowdsec-firewall-bouncer-register.serviceConfig.DynamicUser = lib.mkForce false;
  systemd.services.crowdsec-firewall-bouncer.after = [ "crowdsec-firewall-bouncer-register.service" ];

  # Per-route CrowdSec bouncer for Traefik (unlike the firewall bouncer
  # above, this only blocks requests on routers that reference the
  # "crowdsec-bouncer" middleware - see traefik-config/middlewares.nix).
  # Requires a bouncer key minted on the host first: see secrets/README
  # note next to crowdsec-traefik-bouncer.age.
  age.secrets.crowdsec-traefik-bouncer = {
    file = ../../secrets/homelab-nixos-btw/crowdsec-traefik-bouncer.age;
    owner = "traefik";
  };

  services.traefik.staticConfigOptions.experimental.localPlugins.${traefikCrowdsecPluginAlias}.moduleName =
    traefikCrowdsecPluginModule;

  systemd.tmpfiles.rules = [
    "d ${config.services.traefik.dataDir}/plugins-local/src/github.com/maxlerebourg 0750 traefik traefik -"
    "L+ ${config.services.traefik.dataDir}/plugins-local/src/${traefikCrowdsecPluginModule} - - - - ${traefikCrowdsecPlugin}"
  ];
}