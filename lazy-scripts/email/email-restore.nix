{
  config,
  pkgs,
  ...
}:

let
  email-restore = pkgs.writeShellApplication {
    name = "email-restore";
    runtimeInputs = [
      pkgs.openssh
      pkgs.gnutar
      pkgs.coreutils
      pkgs.findutils
      pkgs.postgresql_18 # matches services.postgresql.package in modules/email/postgress.nix
    ];
    text = ''
      # Reuses the same SSH key as email-backup.nix (secret declared there).
      export SSH_KEY="${config.age.secrets.stalwart-backup-ssh-key.path}"
      ${builtins.readFile ./bash-scripts/email-restore.sh}
    '';
  };
in
{
  environment.systemPackages = [ email-restore ];
}
