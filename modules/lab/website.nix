{ inputs, config, ... }:

{
  imports = [
    "${inputs.pawprints-arcade}"
    inputs.media-tools.nixosModules.default
    inputs.translink-map.nixosModules.default
  ];
  services.pawprints-arcade.dataDir = "/homelab/hundred-hues";
  services.pawprints-arcade.admins = [ "javi" ];
  services.pawprints-arcade.shareUrl = "https://pawprints-arcade.jv.ax";
  services.pawprints-arcade.smtp = {
    host = "10.10.1.150";
    port = 2500;
    from = "noreply@javamurray.com";
  };

  age.secrets.yt-dl-password.file = ../../secrets/homelab-nixos-btw/yt-dl-password.age;
  services.media-tools = {
    enable = true;
    port = 8099;
    dataDir = "/homelab/media-tools";
    maxFileSizeMB = 15360;
    storageBudgetMB = 61440;
    passwordFile = config.age.secrets.yt-dl-password.path;
    publicUrl = "https://tools.jv.ax";
    cookieDomain = "tools.jv.ax";
    stems = {
      enable = true;
      url = "https://stems.tools.jv.ax";
      dataDir = "/homelab/media-tools-stems";
    };
    backgroundRemoval.enable = true;
  };

  age.secrets.translink-api-key.file = ../../secrets/homelab-nixos-btw/translink-api-key.age;
  age.secrets.tomtom-api-key.file = ../../secrets/homelab-nixos-btw/tomtom-api-key.age;
  services.translink-map = {
    enable = true;
    port = 8096;
    apiKeyFile = config.age.secrets.translink-api-key.path;
    tomtomKeyFile = config.age.secrets.tomtom-api-key.path;
  };

  systemd.tmpfiles.rules = [
    "L+ /homelab/javamurray - - - - ${inputs.javamurraywebsite}"
    "L+ /homelab/government_crow_website - - - - ${inputs.government_crow_website}"
  ];
  services.nginx = {
    enable = true;
    commonHttpConfig = "absolute_redirect off;";
    virtualHosts."javamurray.com" = {
      listen = [
        {
          addr = "127.0.0.1";
          port = 8081;
        }
      ];
      root = "/homelab/javamurray/public";
    };
    virtualHosts."government_crow_website" = {
      listen = [
        {
          addr = "127.0.0.1";
          port = 8082;
        }
      ];
      root = "/homelab/government_crow_website/public";
    };
  };

  services.traefik.dynamicConfigOptions = {
    http.routers.javamurray = {
      rule = "Host(`javamurray.com`) || Host(`www.javamurray.com`)";
      entryPoints = [ "https-web" ];
      service = "javamurray";
      middlewares = [ "redirect-to-www" ];
      tls.certResolver = "letsencrypt";
    };
    http.services.javamurray.loadBalancer.servers = [ { url = "http://127.0.0.1:8081"; } ];

    http.routers.government_crow_website = {
      rule = "Host(`governmentcrow.net`) || Host(`www.governmentcrow.net`)";
      entryPoints = [ "https-web" ];
      service = "government_crow_website";
      middlewares = [ "redirect-to-www" ];
      tls.certResolver = "letsencrypt";
    };
    http.services.government_crow_website.loadBalancer.servers = [ { url = "http://127.0.0.1:8082"; } ];

    http.routers.pawprints_arcade = {
      rule = "Host(`pawprints-arcade.jv.ax`)";
      entryPoints = [ "https-web" ];
      service = "hundred-hues";
      tls.certResolver = "letsencrypt";
    };
    http.routers.pawprints_arcade_redirect = {
      rule = "Host(`hundred-hues.jv.ax`) || Host(`www.hundred-hues.jv.ax`) || Host(`hh.jv.ax`) || Host(`www.pawprints-arcade.jv.ax`)";
      entryPoints = [ "https-web" ];
      middlewares = [
        "old-hues-home"
        "old-hues-rest"
      ];
      service = "hundred-hues";
      tls.certResolver = "letsencrypt";
    };
    http.middlewares.old-hues-home.redirectRegex = {
      regex = "^https://[^/]+/?$";
      replacement = "https://pawprints-arcade.jv.ax/hundredhues";
      permanent = true;
    };
    http.middlewares.old-hues-rest.redirectRegex = {
      regex = "^https://[^/]+/(.*)";
      replacement = "https://pawprints-arcade.jv.ax/\${1}";
      permanent = true;
    };
    http.services.hundred-hues.loadBalancer.servers = [ { url = "http://127.0.0.1:8090"; } ];

    http.routers.media-tools = {
      rule = "Host(`tools.jv.ax`)";
      entryPoints = [ "https-web" ];
      service = "media-tools";
      tls.certResolver = "letsencrypt";
    };
    http.routers.media-tools-old = {
      rule = "Host(`dl.jv.ax`)";
      entryPoints = [ "https-web" ];
      middlewares = [ "dl-to-tools" ];
      service = "media-tools";
      tls.certResolver = "letsencrypt";
    };
    http.middlewares.dl-to-tools.redirectRegex = {
      regex = "^https://[^/]+/.*";
      replacement = "https://tools.jv.ax/downloader";
      permanent = true;
    };
    http.services.media-tools.loadBalancer.servers = [ { url = "http://127.0.0.1:8099"; } ];

    http.routers.media-tools-stems = {
      rule = "Host(`stems.tools.jv.ax`)";
      entryPoints = [ "https-web" ];
      middlewares = [ "media-tools-auth" ];
      service = "media-tools-stems";
      tls.certResolver = "letsencrypt";
    };
    http.middlewares.media-tools-auth.forwardAuth.address = "http://127.0.0.1:8099/auth/check";
    http.services.media-tools-stems.loadBalancer.servers = [ { url = "http://127.0.0.1:8100"; } ];

    http.routers.translink-map = {
      rule = "Host(`translink.jv.ax`)";
      entryPoints = [ "https-web" ];
      service = "translink-map";
      tls.certResolver = "letsencrypt";
    };
    http.services.translink-map.loadBalancer.servers = [ { url = "http://127.0.0.1:8096"; } ];
  };
}
