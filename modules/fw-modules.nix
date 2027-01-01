{ pkgs, inputs, ... }:
let
  unstable = import inputs.nixpkgs-unstable {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };
in
{
  imports = [
    ./apps/firefox.nix
    ./apps/steam.nix
    ./apps/vs-code.nix
    ./apps/eez-studio.nix
    ./apps/discord.nix
    ./apps/first-driver-station.nix
    ./apps/open-ds.nix
    ./apps/mixxx.nix
    ./apps/cursefoge.nix
    ## scirpts
    ../lazy-scripts/fw/app-focus-or-launch.nix
    ../lazy-scripts/fw/mango-app-focus-or-launch.nix
    ../lazy-scripts/fw/macropad.nix
    ../lazy-scripts/fw/ipad-monitor.nix
    ../lazy-scripts/fw/dl-script.nix
    # ../lazy-scripts/fw/mcdns.nix
  ];

  # Matrix client, v2. Not in nixpkgs; packaged by the flake input instead.
  programs.sable.enable = true;

  environment.systemPackages = with pkgs; [
    fwupd
    system-config-printer # GUI for managing CUPS printers

    # -- Core CLI tools --
    qmk
    jdk25

    obs-studio

    # -- Communication --
    element-desktop
    slack
    teams-for-linux

    # -- Games --
    modrinth-app
    lunar-client

    # -- Media / Audio --

    pear-desktop
    easyeffects
    unstable.orca-slicer
    reaper
    blender # docker
    hugo
    # -- Hyprland integration --
    yazi
    udiskie # USB auto-mount daemon, started by hyprland.lua
    zsh
    pipewire # audio driver
    wireplumber # audio driver

    kdePackages.dolphin
    kdePackages.ark # archive extraction/creation context-menu actions in dolphin
    kdePackages.gwenview
    kdePackages.kimageformats # avif, heif, psd, xcf, jxl...
    qt6.qtimageformats # webp, tiff, and friends

    # -- Qt theming engine (makes QT_QPA_PLATFORMTHEME=qt6ct and style=kvantum actually do something) --
    qt6Packages.qt6ct
    qt6Packages.qtstyleplugin-kvantum
    libsForQt5.qt5ct
    libsForQt5.qtstyleplugin-kvantum

    # -- archive backends used by ark --
    unzip
    zip
    p7zip
    unrar
    libarchive

    kitty
    playerctl
    swayosd
    cliphist
    wl-clipboard
    grim
    slurp

    crosspipe
    satty

    papirus-icon-theme # or colloid-icon-theme — vinceliuice, pairs with Orchis
    adwaita-icon-theme # fallback for icons the main theme lacks
    hicolor-icon-theme

    alacritty

    # -- fonts --
    nerd-fonts.geist-mono
  ];
}
