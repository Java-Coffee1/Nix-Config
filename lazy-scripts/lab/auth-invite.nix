{ config, pkgs, ... }: {
  age.secrets.authentik-token = {
    file = ../../secrets/homelab-nixos-btw/authentik-token.age;
    owner = "javi";
  };

  environment.systemPackages = [
    (pkgs.writeShellApplication {
      name = "auth-invite";
      runtimeInputs = [
        pkgs.curl
        pkgs.jq
        pkgs.coreutils
        pkgs.gum
      ];
      text = ''
        export AUTHENTIK_URL=https://auth.javamurray.com
        AUTHENTIK_TOKEN=$(cat ${config.age.secrets.authentik-token.path})
        export AUTHENTIK_TOKEN
        # Rebuilt via the invitation wizard after the sso-nixos-btw migration;
        # it landed on this slug instead of the script's own default.
        export FLOW_SLUG=enrollment-with-invitation
        ${builtins.readFile ./bash-scripts/auth-invite.sh}
      '';
    })
  ];
}
