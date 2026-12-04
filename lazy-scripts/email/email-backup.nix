#to run backup do stalwart-backup
{
  config,
  lib,
  pkgs,
  ...
}:

let
  stalwart-backup = pkgs.writeShellApplication {
    name = "stalwart-backup";
    runtimeInputs = [
      pkgs.openssh
      pkgs.gnutar
      pkgs.gzip
      pkgs.coreutils
      pkgs.findutils
      pkgs.postgresql_18 # matches services.postgresql.package in modules/email/postgress.nix
    ];
    text = ''
      export SSH_KEY="${config.age.secrets.stalwart-backup-ssh-key.path}"
      ${builtins.readFile ./bash-scripts/email-backup.sh}
    '';
  };
in
{
  age.secrets.stalwart-backup-ssh-key = {
    file = ../../secrets/email-nixos-btw/stalwart-backup-ssh-key.age;
    owner = "root";
    mode = "400";
  };

  systemd.tmpfiles.rules = [ "d /homelab/backup-staging/stalwart 0700 root root -" ];

  environment.systemPackages = [ stalwart-backup ];

  systemd.services.stalwart-backup = {
    description = "Tar and scp the Stalwart mail server's data to the homelab backup host";
    after = [ "docker-stalwart.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = lib.getExe stalwart-backup;
    };
  };

  systemd.timers.stalwart-backup = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true; # catches up if the machine was off at the scheduled time
    };
  };
}
