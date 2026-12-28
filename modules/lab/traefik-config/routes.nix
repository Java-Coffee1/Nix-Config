{ lib, ... }:

let
  # one router + one service per app
  mkApp =
    name:
    {
      host,
      url,
      middlewares ? [ ],
    }:
    {
      http.routers.${name} = {
        rule = "Host(`${host}`)";
        entryPoints = [ "https-web" ];
        service = name;
        inherit middlewares;
        tls.certResolver = "letsencrypt";
      };
      http.services.${name}.loadBalancer.servers = [ { inherit url; } ];
    };

  authentik = [ "middlewares-authentik" ];
in
{
  services.traefik.dynamicConfigOptions = lib.mkMerge [
    (mkApp "authentik" {
      host = "auth.javamurray.com";
      url = "http://10.10.1.150:9000";
    })
    (mkApp "authentik-redirect" {
      host = "authentik.javamurray.com";
      url = "http://127.0.0.1"; # noop, the redirect middleware answers
      middlewares = [ "redirect-to-new" ];
    })
    {
      http.middlewares.redirect-to-new.redirectRegex = {
        regex = "^https?://authentik\\.javamurray\\.com/(.*)";
        replacement = "https://auth-old.javamurray.com/\${1}";
        permanent = true;
      };
    }
    {
      http.routers.traefik-dashboard = {
        rule = "Host(`traefik.jv.ax`)";
        entryPoints = [ "https-web" ];
        service = "api@internal";
        middlewares = authentik;
        tls.certResolver = "letsencrypt";
      };
    }
    # (mkApp "copy-party" {
    #   host = "fs.javamurray.com";
    #   url = "http://oauth2-proxy:4180";
    # })
    # (mkApp "planka" {
    #   host = "kanban.javamurray.com";
    #   url = "http://planka:1337";
    # })
    # (mkApp "immich" {
    #   host = "photos.javamurray.com";
    #   url = "http://immich-server:2283";
    #   middlewares = [ "immich-upload" ];
    # })
    # (mkApp "openwebui" {
    #   host = "ai.javamurray.com";
    #   url = "http://open-webui:8080";
    # })
    (mkApp "rickroll" {
      host = "jv.ax";
      url = "http://127.0.0.1"; # noop, the redirect middleware answers
      middlewares = [ "rickroll" ];
    })
    # (mkApp "ConvertX" {
    #   host = "convert.javamurray.com";
    #   url = "http://convertx:3000";
    # })
    # (mkApp "Metube" {
    #   host = "ytdl.javamurray.com";
    #   url = "http://metube:8081";
    # })
    # (mkApp "homepage" {
    #   host = "home.javamurray.com";
    #   url = "http://homepage:3000";
    #   middlewares = authentik;
    # })
    # (mkApp "prowlarr"{
    #   host = "prowlarr.jv.ax";
    #   url = "http://10.10.1.105:9696";
    #   middleware = authentik;
    # })
    (mkApp "seerr" {
      host = "get-media.jv.ax";
      url = "http://10.10.1.105:5055";
    })
    (mkApp "sonarr" {
      host = "sonarr.jv.ax";
      url = "http://10.10.1.105:8989";
      middlewares = authentik;
    })
    (mkApp "radarr" {
      host = "radarr.jv.ax";
      url = "http://10.10.1.105:7878";
      middlewares = authentik;
    })
    (mkApp "qbittorrent" {
      host = "qbit.jv.ax";
      url = "http://10.10.1.105:8012";
      middlewares = authentik;
    })
    (mkApp "forgejo" {
      host = "git.jv.ax";
      url = "http://127.0.0.1:3005";
      middlewares = [
        "middlewares-rate-limit"
        "crowdsec-bouncer"
      ];
    })
    (mkApp "mc-panel" {
      host = "mc-panel.jv.ax";
      url = "http://10.10.1.200:8090";
    })
    (mkApp "bulwark" {
      host = "jmail.jv.ax";
      url = "http://127.0.0.1:8092";
    })
    {
      http.routers.jmail-m-redirect = {
        rule = "Host(`m.jv.ax`)";
        entryPoints = [ "https-web" ];
        service = "bulwark";
        middlewares = [ "jmail-m-redirect" ];
        tls.certResolver = "letsencrypt";
      };
      http.middlewares.jmail-m-redirect.redirectRegex = {
        regex = "^https://[^/]+/(.*)";
        replacement = "https://jmail.jv.ax/\${1}";
        permanent = true;
      };
    }
    # (mkApp "Immich" {
    #   host = "photos.javamurray.com";
    #   url = "http://10.10.1.150:2283";
    # })
    # (mkApp "Mainsail" {
    #   host = "mainsail.javamurray.com";
    #   url = "http://10.25.25.99:80";
    #   middlewares = authentik;
    # })
    # (mkApp "ArchiveBox" {
    #   host = "archive.javamurray.com";
    #   url = "http://archivebox:8000";
    #   middlewares = authentik;
    # })
  ];
}
