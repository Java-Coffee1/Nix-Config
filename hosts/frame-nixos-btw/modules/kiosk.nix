{ pkgs, ... }:
let
  kioskStart = pkgs.writeShellScript "frame-kiosk-start" ''
    ${pkgs.xorg.xset}/bin/xset s off
    ${pkgs.xorg.xset}/bin/xset s noblank
    ${pkgs.xorg.xset}/bin/xset dpms 0 0 0

    until ${pkgs.curl}/bin/curl -fs http://localhost:8080 >/dev/null; do
      sleep 1
    done

    exec ${pkgs.chromium}/bin/chromium \
      --kiosk \
      --noerrdialogs \
      --disable-infobars \
      --disable-session-crashed-bubble \
      --no-first-run \
      --autoplay-policy=no-user-gesture-required \
      http://localhost:8080
  '';
in
{
  hardware.graphics.enable = true;

  users.users.frame = {
    isNormalUser = true;
    description = "ImmichFrame kiosk session";
    extraGroups = [
      "video"
      "render"
      "input"
    ];
  };

  environment.systemPackages = [
    pkgs.xorg.xorgserver
    pkgs.xorg.xinit
    pkgs.xorg.xset
    pkgs.chromium
  ];

  # No display manager - this box only ever runs one session, so X +
  # chromium are started straight from a systemd unit. `-ac` disables
  # Xorg's xauth access control, so the display-schedule services below
  # can send xset commands as root without juggling Xauthority.
  systemd.services.frame-kiosk = {
    description = "ImmichFrame kiosk display";
    after = [ "docker-immichframe.service" ];
    wants = [ "docker-immichframe.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      User = "frame";
      Restart = "always";
      RestartSec = 5;
      ExecStart = "${pkgs.xorg.xinit}/bin/xinit ${kioskStart} -- ${pkgs.xorg.xorgserver}/bin/X :0 -nolisten tcp -ac";
    };
  };

  ########################
  ## Display on/off schedule
  ########################
  systemd.services.frame-display-off = {
    description = "Turn off the frame's display";
    serviceConfig = {
      Type = "oneshot";
      Environment = "DISPLAY=:0";
      ExecStart = "${pkgs.xorg.xset}/bin/xset dpms force off";
    };
  };
  systemd.timers.frame-display-off = {
    description = "Turn off the frame's display nightly";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "23:00";
      Persistent = true;
    };
  };

  systemd.services.frame-display-on = {
    description = "Turn on the frame's display";
    serviceConfig = {
      Type = "oneshot";
      Environment = "DISPLAY=:0";
      ExecStart = "${pkgs.xorg.xset}/bin/xset dpms force on";
    };
  };
  systemd.timers.frame-display-on = {
    description = "Turn on the frame's display every morning";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "07:00";
      Persistent = true;
    };
  };
}
