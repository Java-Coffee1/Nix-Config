{ config, ... }:
{
  services.traefik.dynamicConfigOptions.http.middlewares = {
    # https://github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin -
    # per-route CrowdSec bouncer (unlike crowdsec-firewall-bouncer in
    # crowdsec.nix, this only blocks requests on routers that list this
    # middleware, e.g. forgejo). "stream" mode means it polls CrowdSec's
    # LAPI for the decision list rather than querying it per-request.
    crowdsec-bouncer.plugin.crowdsec-bouncer = {
      enabled = true;
      crowdsecMode = "stream";
      crowdsecLapiScheme = "http";
      crowdsecLapiHost = "127.0.0.1:8080";
      crowdsecLapiKeyFile = config.age.secrets.crowdsec-traefik-bouncer.path;
    };
    # https://github.com/goauthentik/authentik/issues/2366
    middlewares-authentik.forwardAuth = {
      address = "http://10.10.1.150:9000/outpost.goauthentik.io/auth/traefik";
      trustForwardHeader = true;
      authResponseHeaders = [
        "X-authentik-username"
        "X-authentik-groups"
        "X-authentik-email"
        "X-authentik-name"
        "X-authentik-uid"
        "X-authentik-jwt"
        "X-authentik-meta-jwks"
        "X-authentik-meta-outpost"
        "X-authentik-meta-provider"
        "X-authentik-meta-app"
        "X-authentik-meta-version"
      ];
    };

    middlewares-rate-limit.rateLimit = {
      average = 300;
      burst = 500;
    };

    middlewares-compress.compress = { };

    chain-no-auth.chain.middlewares = [ "middlewares-compress" ];

    rickroll.redirectRegex = {
      regex = "^https?://jv.ax/?(.*)";
      replacement = "https://javamurray.com/\${1}";
      permanent = true;
    };

    immich-upload.buffering = {
      maxRequestBodyBytes = 53687091200;
      memRequestBodyBytes = 209715200;
    };

    # Security headers middleware
    jellyfin-security-headers.headers = {
      # SSL/HTTPS redirects
      sslRedirect = true;
      sslHost = "jelly.javamurray.com";
      sslForceHost = true;

      # Security headers
      stsSeconds = 315360000;
      stsIncludeSubdomains = true;
      stsPreload = true;
      forceSTSHeader = true;
      frameDeny = true;
      contentTypeNosniff = true;

      # Custom headers
      customResponseHeaders = {
        X-Robots-Tag = "noindex,nofollow,nosnippet,noarchive,notranslate,noimageindex";
        X-XSS-Protection = "1; mode=block";
      };

      customFrameOptionsValue = "allow-from https://jelly.javamurray.com";
    };

    # redirect bare domain to www (works for any domain)
    redirect-to-www.redirectRegex = {
      regex = "^https?://([^/.]+\\.[^/.]+)/(.*)";
      replacement = "https://www.\${1}/\${2}";
      permanent = true;
    };
  };
}
