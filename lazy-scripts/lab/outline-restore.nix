{ pkgs, ... }:

let
  outline-restore = pkgs.writeShellApplication {
    name = "outline-restore";
    runtimeInputs = [
      pkgs.gnutar
      pkgs.coreutils
      pkgs.findutils
      pkgs.postgresql_18 # matches services.postgresql.package in modules/lab/postgress.nix
    ];
    text = builtins.readFile ./bash-scripts/outline-restore.sh;
  };
in
{
  environment.systemPackages = [ outline-restore ];
}
