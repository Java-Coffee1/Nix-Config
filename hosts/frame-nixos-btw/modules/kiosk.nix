{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.frame.displaySchedule;

  kioskStart = pkgs.writeShellScript "frame-kiosk-start" ''
    ${pkgs.xorg.xset}/bin/xset s off
    ${pkgs.xorg.xset}/bin/xset s noblank
    ${pkgs.xorg.xset}/bin/xset dpms 0 0 0

    until ${pkgs.curl}/bin/curl -fs http://localhost:8080 >/dev/null; do
      sleep 1
    done

    # There's no window manager running (single-session kiosk, nothing to
    # grant --kiosk's fullscreen request), so Chromium otherwise just opens
    # at some default window size in the corner instead of filling the
    # screen. Passing the real screen size explicitly fixes that regardless
    # of a WM.
    RESOLUTION=$(${pkgs.xorg.xdpyinfo}/bin/xdpyinfo | ${pkgs.gawk}/bin/awk '/dimensions:/{print $2}')

    # No physical mouse, but the touchscreen generates pointer motion too,
    # which would otherwise un-hide the cursor on every tap.
    ${pkgs.unclutter-xfixes}/bin/unclutter --start-hidden --hide-on-touch &

    exec ${pkgs.chromium}/bin/chromium \
      --kiosk \
      --window-position=0,0 \
      --window-size="''${RESOLUTION/x/,}" \
      --noerrdialogs \
      --disable-infobars \
      --disable-session-crashed-bubble \
      --no-first-run \
      --autoplay-policy=no-user-gesture-required \
      http://localhost:8080
  '';
in
{
  options.frame.displaySchedule.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Turn the frame's display off at night (23:30) and back on in the morning (07:30). Flip to false in the host's default.nix to leave it on, e.g. while testing.";
  };

  config = lib.mkMerge [
    {
      hardware.graphics.enable = true;

      # Otherwise getty auto-starts on tty1 as soon as the kernel activates
      # that VT - well before frame-kiosk is ready (it waits on Docker), so
      # a real "login:" prompt would flash on screen first. frame-kiosk's
      # `conflicts` already kills it once started, but disabling it
      # outright closes that race instead of just reacting to it.
      systemd.services."getty@tty1".enable = false;
      systemd.services."autovt@tty1".enable = false;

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
        after = [
          "docker-immichframe.service"
          "systemd-logind.service"
        ];
        wants = [ "docker-immichframe.service" ];
        conflicts = [ "getty@tty1.service" ];
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          User = "frame";
          # No display manager means nothing else sets up a logind seat
          # session for `frame`, so Xorg can't get VT/DRM permissions on its
          # own (EE parse_vt_settings: Cannot open /dev/tty0). PAMName=login
          # + TTYPath is the same mechanism getty@.service uses to register
          # a real session on that VT.
          PAMName = "login";
          TTYPath = "/dev/tty1";
          TTYReset = true;
          TTYVHangup = true;
          TTYVTDisallocate = true;
          StandardInput = "tty";
          Restart = "always";
          RestartSec = 5;
          # No services.xserver here (hand-rolled X, see above), so none of
          # the usual input-driver wiring happens either: every input
          # device - keyboard, trackpad, touchscreen, stylus - was hitting
          # "No input driver specified, ignoring this device." in Xorg.0.log
          # with no libinput module on the search path and no xorg.conf.d to
          # bind it. xf86-input-libinput ships the standard catchall
          # InputClass snippet (pointer/keyboard/touchpad/touchscreen/tablet)
          # that every distro uses; pointing -configdir straight at it
          # avoids hand-writing the same thing.
          ExecStart = "${pkgs.xorg.xinit}/bin/xinit ${kioskStart} -- ${pkgs.xorg.xorgserver}/bin/X :0 vt1 -nolisten tcp -ac -modulepath ${pkgs.xorg.xorgserver}/lib/xorg/modules,${pkgs.xf86-input-libinput}/lib/xorg/modules -configdir ${pkgs.xf86-input-libinput}/share/X11/xorg.conf.d";
        };
      };
    }
    (lib.mkIf cfg.enable {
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
          OnCalendar = "23:30";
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
          OnCalendar = "07:30";
          Persistent = true;
        };
      };
    })
  ];
}
