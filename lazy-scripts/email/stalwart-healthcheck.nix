{ lib, pkgs, ... }:
let
  healthcheckUrl = "https://hc-ping.com/114249d1-f885-4438-9ab2-1210beef5727";
  stalwart-healthcheck = pkgs.writeShellApplication {
    name = "stalwart-healthcheck";
    runtimeInputs = [ pkgs.curl ];
    text = ''
      code="$(curl -sS -k --max-time 5 -o /dev/null -w '%{http_code}' https://127.0.0.1/.well-known/jmap || true)"
      if [[ "$code" =~ ^[0-9]{3}$ ]]; then
        curl -fsS --max-time 10 -o /dev/null "${healthcheckUrl}"
      else
        curl -fsS --max-time 10 -o /dev/null "${healthcheckUrl}/fail" || true
      fi
    '';
  };
in
{
  environment.systemPackages = [ stalwart-healthcheck ];

  systemd.services.stalwart-healthcheck = {
    description = "Ping healthchecks.io while Stalwart's JMAP port is responding";
    after = [ "docker-stalwart.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = lib.getExe stalwart-healthcheck;
    };
  };

  systemd.timers.stalwart-healthcheck = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "2m";
      OnUnitActiveSec = "5m";
      Persistent = true;
    };
  };
}
