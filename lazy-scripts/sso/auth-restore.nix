{ pkgs, ... }:

let
  auth-restore = pkgs.writeShellApplication {
    name = "auth-restore";
    runtimeInputs = [
      pkgs.gnutar
      pkgs.coreutils
      pkgs.findutils
      pkgs.postgresql_18 # matches services.postgresql.package in hosts/sso-nixos-btw/modules/postgress.nix
    ];
    text = builtins.readFile ./bash-scripts/auth-restore.sh;
  };
in
{
  environment.systemPackages = [ auth-restore ];
}
