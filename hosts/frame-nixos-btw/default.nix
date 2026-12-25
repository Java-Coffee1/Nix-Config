{ lib, ... }:

{
  imports = [
    ../common.nix
    ../../modules/default.nix
    ./hardware-configuration.nix

    # modules/immichframe.nix
    # modules/kiosk.nix
  ];

  ########################
  ## Boot
  ########################
  # Assumes UEFI. If the real hardware is BIOS-only, switch to the
  # grub.device = "/dev/sda" style used by the other hosts instead.
  boot.loader.systemd-boot.enable = lib.mkDefault true;
  boot.loader.efi.canTouchEfiVariables = lib.mkDefault true;

  ########################
  ## Networking
  ########################
  # DHCP via NetworkManager - the real NIC name isn't known until this is
  # installed on actual hardware, so no static interfaces.* block yet.
  networking.networkmanager.enable = true;

  ############################################
  ## Users & Security
  ############################################
  users.users.javi.extraGroups = [ "networkmanager" ];

  users.users.javi.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINQ2c0GzlVMjV06CS7bWbCaAbzG2+7g5FCg/vClJPe0C" # shel laptop
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGQ+MKzP6XyJfJ/UX/lLkgxuVdF/lBZw2Pynhyn8pBnP ipadsshkey"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILxWxbeAk3VSguxZl9MzZ93ztk3SgwlRKs94TzE6Cjzm iPhonekey"
  ];
}
