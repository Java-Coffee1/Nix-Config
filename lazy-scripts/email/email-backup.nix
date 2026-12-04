#to run backup do stalwart-backup
{
  config,
  lib,
  pkgs,
  ...
}:

let
  healthcheckUrl = "https://hc-ping.com/114249d1-f885-4438-9ab2-1210beef5727";

  stalwart-backup = pkgs.writeShellApplication {
    name = "stalwart-backup";
    runtimeInputs = [
      pkgs.openssh
      pkgs.gnutar
      pkgs.gzip
      pkgs.coreutils
      pkgs.findutils
      pkgs.curl
      pkgs.postgresql_18
    ];
    text = ''
      export SSH_KEY="${config.age.secrets.stalwart-backup-ssh-key.path}"
      export HEALTHCHECK_URL="${healthcheckUrl}"
      DISCORD_WEBHOOK_URL="$(cat "${config.age.secrets.stalwart-backup-discord-webhook.path}")"
      export DISCORD_WEBHOOK_URL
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

  age.secrets.stalwart-backup-discord-webhook = {
    file = ../../secrets/email-nixos-btw/stalwart-backup-discord-webhook.age;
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
      OnCalendar = "*-*-* 00/6:00:00";
      Persistent = true; # catches up if the machine was off at the scheduled time
    };
  };
}
