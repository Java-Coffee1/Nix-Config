{ config, lib, ... }:

{
  imports = [
    ../common.nix
    ../../modules/default.nix
    ./hardware-configuration.nix

    modules/immichframe.nix
    modules/kiosk.nix
  ];

  ########################
  ## Boot
  ########################
  # Surface Pro firmware is UEFI-only (no CSM/legacy boot on any Surface
  # model), so this stays on systemd-boot. install.sh now partitions with
  # a real GPT+ESP when it detects a UEFI installer environment.
  boot.loader.systemd-boot.enable = lib.mkDefault true;
  boot.loader.efi.canTouchEfiVariables = lib.mkDefault true;

  ########################
  ## Display
  ########################
  # Flip to false to leave the screen on around the clock, e.g. while testing.
  frame.displaySchedule.enable = true;

  ########################
  ## Networking
  ########################
  age.secrets.wifi-psk.file = ../../secrets/frame-nixos-btw/wifi-psk.age;

  networking.networkmanager.enable = true;
  networking.networkmanager.ensureProfiles = {
    environmentFiles = [ config.age.secrets.wifi-psk.path ];

    profiles.Sammy = {
      connection = {
        id = "Sammy";
        type = "wifi";
        interface-name = "wlp0s20f3";
        autoconnect = "true";
      };
      wifi = {
        mode = "infrastructure";
        ssid = "Sammy";
      };
      wifi-security = {
        key-mgmt = "wpa-psk";
        psk = "$WIFI_PASSWORD";
      };
      ipv4 = {
        method = "manual";
        address1 = "10.25.25.50/24,10.25.25.1";
        dns = "10.1.2.10;1.1.1.1;8.8.8.8;";
      };
      ipv6 = {
        method = "disabled";
      };
    };
  };

  ############################################
  ## Users & Security
  ############################################
  users.users.javi.extraGroups = [ "networkmanager" ];

  users.users.javi.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGQ+MKzP6XyJfJ/UX/lLkgxuVdF/lBZw2Pynhyn8pBnP ipadsshkey"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILxWxbeAk3VSguxZl9MzZ93ztk3SgwlRKs94TzE6Cjzm iPhonekey"
  ];
}
