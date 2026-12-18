{ config, pkgs, ... }:

{
  age.secrets.cf_api_token.file = ../../secrets/fw-nixos-btw/cf_api_token.age;

  environment.systemPackages = [
    (pkgs.writeShellApplication {
      name = "mcdns";
      runtimeInputs = [
        pkgs.curl
        pkgs.jq
      ];
      text = ''
        export CF_API_TOKEN="$(cat ${config.age.secrets.cf_api_token.path})"
        exec ${./mcdns.sh} "$@"
      '';
    })
  ];
}
