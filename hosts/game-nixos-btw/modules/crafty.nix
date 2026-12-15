{ config, inputs, ... }:

let
  uids = import ../../../modules/shared-uids.nix;
in
{
  imports = [ inputs.crafty.nixosModules.default ];

  age.secrets.crafty-oidc-secret.file = ../../../secrets/game-nixos-btw/crafty-oidc-secret.age;
  users.users.crafty.uid = uids.crafty;
  users.groups.crafty.gid = uids.crafty;
  
  services.crafty-controller = {
    enable = true;
    settings.trusted_proxies = [ "127.0.0.1" ];
    dataDir = "/homelab/crafty";
    oidc = {
      enable = true;
      issuer = "https://auth.javamurray.com/application/o/minecraft-panel/";
      clientId = "rI0UgfPaqHCpkFVfpmYVz6usFdUXpp5X9FjgsxDw";
      clientSecretFile = config.age.secrets.crafty-oidc-secret.path;
      adminGroups = [ "Admin" ];
      allowedGroups = [ "mc-panel" ];
      hidePasswordLogin = true;
    };
  };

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
