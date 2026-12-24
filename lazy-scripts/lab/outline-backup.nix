#to run backup do outline-backup
{
  config,
  lib,
  pkgs,
  ...
}:

let
  outline-backup = pkgs.writeShellApplication {
    name = "outline-backup";
    runtimeInputs = [
      pkgs.gnutar
      pkgs.gzip
      pkgs.coreutils
      pkgs.findutils
      pkgs.curl
      pkgs.postgresql_18 # matches services.postgresql.package in modules/lab/postgress.nix
    ];
    text = ''
      DISCORD_WEBHOOK_URL="$(cat "${config.age.secrets.outline-backup-discord-webhook.path}")"
      export DISCORD_WEBHOOK_URL
      ${builtins.readFile ./bash-scripts/outline-backup.sh}
    '';
  };
in
{
  age.secrets.outline-backup-discord-webhook = {
    file = ../../secrets/homelab-nixos-btw/outline-backup-discord-webhook.age;
    owner = "root";
    mode = "400";
  };

  # Shared with outline-restore.nix, which stages extracted archives here too.
  systemd.tmpfiles.rules = [ "d /homelab/backup-staging/outline 0700 root root -" ];

  environment.systemPackages = [ outline-backup ];

  systemd.services.outline-backup = {
    description = "Tar Outline's data dir + a scoped outline_db dump to the NFS backup share";
    after = [
      "outline.service"
      "postgresql.service"
    ];
    unitConfig.RequiresMountsFor = [ "/homelab/nfs/data-dumpster" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = lib.getExe outline-backup;
    };
  };

  systemd.timers.outline-backup = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 03:30:00";
      Persistent = true; # catches up if the machine was off at the scheduled time
    };
  };
}
