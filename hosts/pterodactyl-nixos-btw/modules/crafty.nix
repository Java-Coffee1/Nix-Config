{ config, inputs, ... }:

{
  imports = [ inputs.crafty.nixosModules.default ];

  age.secrets.crafty-oidc-secret.file = ../../../secrets/pterodactyl-nixos-btw/crafty-oidc-secret.age;

  services.crafty-controller = {
    enable = true;
    settings.trusted_proxies = [ "127.0.0.1" ];
    dataDir = "/homelab/crafty";
    oidc = {
      enable = true;
      issuer = "https://auth.jv.ax/application/o/crafty/";
      clientId = "xnPYKGQ0Uyl4ViM6ylnRTOsuin58NI55O2sST74T";
      # placeholder value "12345" for now - re-run `agenix -e
      # pterodactyl-nixos-btw/crafty-oidc-secret.age` from secrets/ with the
      # real Authentik client secret, no config change needed after that
      clientSecretFile = config.age.secrets.crafty-oidc-secret.path;
      adminGroups = [ "Admins" ];
      allowedGroups = [ "mc-panel" ];  # optional: everyone else gets refused
      buttonText = "Sign in with Authentik";
    };
  };

  # Crafty only speaks HTTPS, with a self-signed cert (no plain-HTTP mode in
  # nix/module.nix), so nginx terminates that locally and hands Traefik (on
  # homelab-nixos-btw) plain HTTP on port 8090 - the same port the old Pelican
  # panel container used, so modules/lab/traefik-config/routes.nix's
  # mc-panel.jv.ax route keeps working unchanged. trusted_proxies above is
  # "127.0.0.1" because this nginx, not Traefik, is the proxy hop crafty sees.
  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    virtualHosts."mc-panel.jv.ax" = {
      listen = [
        {
          addr = "0.0.0.0";
          port = 8090;
        }
      ];
      locations."/" = {
        proxyPass = "https://127.0.0.1:${toString config.services.crafty-controller.port}";
        proxyWebsockets = true;
        extraConfig = ''
          proxy_ssl_verify off;
        '';
      };
    };
  };

  networking.firewall.allowedTCPPorts = [ 8090 ];
}
