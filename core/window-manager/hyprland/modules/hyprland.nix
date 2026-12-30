{ config, lib, pkgs, ... }:

# System-level config for the Hyprland shell. Needs inputs.noctalia.nixosModules.default
# imported alongside this in any host that sets desktop.hyprland.enable = true.
let
  cfg = config.desktop.hyprland;
in
{
  config = lib.mkIf cfg.enable {
    javi.isGui = true;

    programs.hyprland = {
      enable = true;
      withUWSM = true; # recommended for most users
      xwayland.enable = true; # Xwayland can be disabled.
    };

    programs.noctalia = {
      enable = true;
      # Enables NetworkManager, Bluetooth, UPower, and a power profile service.
      recommendedServices.enable = true;
    };

    services.displayManager.ly = {
      enable = true;
      settings.numlock = true;
    };

    services.xserver = {
      enable = true;
      autoRepeatDelay = 200;
      autoRepeatInterval = 35;
    };

    # Needed for portals (screen share, file pickers, etc.)
    xdg.portal = {
      extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
      config.hyprland = {
        default = [
          "hyprland"
          "gtk"
        ];
        "org.freedesktop.impl.portal.ScreenCast" = [ "hyprland" ];
        "org.freedesktop.impl.portal.Screenshot" = [ "hyprland" ];
      };
    };

    fonts.packages = with pkgs; [ nerd-fonts.jetbrains-mono ];
  };
}
