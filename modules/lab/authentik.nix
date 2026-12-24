{ inputs, config, ... }:

{
  age.secrets.authentik-env.file = ../../secrets/homelab-nixos-btw/authentik-env.age;
  age.secrets.authentik-ldap-env.file = ../../secrets/homelab-nixos-btw/authentik-ldap-env.age;
  imports = [ inputs.authentiknix.nixosModules.default ];
  services.authentik = {
    enable = true;
    createDatabase = false;
    # The environmentFile needs to be on the target host!
    # Best use something like sops-nix or agenix to manage it
    environmentFile = config.age.secrets.authentik-env.path;
    settings = {
      postgresql = {
        host = "/run/postgresql";
        name = "authentik_db";
        user = "authentik";
      };
      email = {
        host = "mail.jv.ax";
        port = 465;
        username = "noreply@javamurray.com";
        use_tls = false;
        use_ssl = true;
        from = "noreply@javamurray.com";
      };
      disable_startup_analytics = true;
      avatars = "initials";
      # Upstream hardcodes a default of 2 workers / 4 threads (8 concurrent
      # request slots), which starves on this host: 5+ embedded proxy
      # providers, Jellyfin LDAP, and copyparty's oauth2-proxy all hit the
      # API constantly, on top of real logins. Quadrupling capacity here.
      web = {
        workers = 4;
        threads = 8;
      };
    };
  };
  services.authentik-ldap = {
    enable = true;
    environmentFile = config.age.secrets.authentik-ldap-env.path;
  };
  services.traefik.dynamicConfigOptions = {
    http = {
      routers.authentik-new = {
        rule = "Host(`auth2.javamurray.com`)";
        entryPoints = [ "https-web" ];
        service = "authentik-new";
        tls.certResolver = "letsencrypt";
      };
      services.authentik-new.loadBalancer.servers = [ { url = "http://127.0.0.1:9000"; } ];
    };
  };
  fileSystems."/var/lib/private/authentik" = {
    device = "/homelab/authentik";
    fsType = "none";
    options = [ "bind" ];
  };

  systemd.tmpfiles.settings."00-homelab"."/homelab/authentik".d = {
    user = "authentik";
    group = "authentik";
    mode = "700";
  };

  # authentik-migrate.service only ordered itself after network-online.target,
  # so on boot it could race postgresql.service and fail with "the database
  # system is not yet accepting connections", cascading into authentik.service
  # and authentik-worker.service failing with 'dependency'.
  systemd.services.authentik-migrate = {
    after = [ "postgresql.service" ];
    requires = [ "postgresql.service" ];
  };

  systemd.services.authentik-ldap.environment = {
    # Bind to loopback only — Jellyfin is the only consumer and it's on this
    # same host. Not exposed via Traefik; firewall doesn't open it either.
    AUTHENTIK_LISTEN__LDAP = "127.0.0.1:3389";
    # Not a secret, so it doesn't need to live in the agenix-encrypted
    # environmentFile alongside AUTHENTIK_TOKEN — same backend Traefik proxies to.
    AUTHENTIK_HOST = "http://127.0.0.1:9000";
  };
}
