{ inputs, config, ... }:

{
  imports = [ inputs.media-tools.nixosModules.default ];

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

  age.secrets.tomtom-api-key.file = ../../secrets/homelab-nixos-btw/tomtom-api-key.age;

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
      middlewares = [
        "redirect-to-www"
        "middlewares-rate-limit"
      ];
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
      middlewares = [ "translink-moved" ];
      service = "noop@internal";
      tls.certResolver = "letsencrypt";
    };
    http.middlewares.translink-moved.redirectRegex = {
      regex = "^https://[^/]+/(.*)";
      replacement = "https://translink.a.jv.ax/\${1}";
      permanent = true;
    };
  };
}
