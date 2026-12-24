#to run backup do auth-backup
{
  config,
  lib,
  pkgs,
  ...
}:

let
  auth-backup = pkgs.writeShellApplication {
    name = "auth-backup";
    runtimeInputs = [
      pkgs.gnutar
      pkgs.gzip
      pkgs.coreutils
      pkgs.findutils
      pkgs.curl
      pkgs.postgresql_18
    ];
    text = ''
      DISCORD_WEBHOOK_URL="$(cat "${config.age.secrets.authentik-backup-discord-webhook.path}")"
      export DISCORD_WEBHOOK_URL
      ${builtins.readFile ./bash-scripts/auth-backup.sh}
    '';
  };
in
{
  age.secrets.authentik-backup-discord-webhook = {
    file = ../../secrets/sso-nixos-btw/authentik-backup-discord-webhook.age;
    owner = "root";
    mode = "400";
  };

  # Shared with auth-restore.nix, which stages extracted archives here too.
  systemd.tmpfiles.rules = [ "d /homelab/backup-staging/authentik 0700 root root -" ];

  environment.systemPackages = [ auth-backup ];

  systemd.services.auth-backup = {
    description = "Tar the Authentik docker data + Postgres dump to the NFS backup share";
    after = [
      "docker-authentik_server.service"
      "postgresql.service"
    ];
    unitConfig.RequiresMountsFor = [ "/homelab/nfs/data-dumpster" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = lib.getExe auth-backup;
    };
  };

  systemd.timers.auth-backup = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 00/6:00:00";
      Persistent = true; # catches up if the machine was off at the scheduled time
    };
  };
}
