{ lib, ... }:

{
  imports = [
    ../common.nix
    ./hardware-configuration.nix
    ../../modules/default.nix
    ../../modules/apps/git.nix

    ###########################
    ## Storage
    ###########################
    ./modules/disko-config.nix
  ];

  ###########################
  ## Networking
  ###########################

  networking = {
    useDHCP = false;
    interfaces.eno1 = {
      useDHCP = false;
      ipv4.addresses = [
        {
          address = "10.25.25.101";
          prefixLength = 24;
        }
      ];
    };
    interfaces.eno2 = {
      useDHCP = false;
      ipv4.addresses = [
        {
          address = "10.30.30.101";
          prefixLength = 24;
        }
      ];
    };

    nameservers = [
      "10.1.2.10"
      "1.1.1.1"
      "8.8.8.8"
    ];
  };

  ############################################
  ## Users & Security
  ############################################
  users.users.nas-admin = {
    isNormalUser = true;
    group = "nas-admin";
    extraGroups = [ "networkmanager" ];
  };
  users.groups.nas-admin = { };

  users.users.nas-admin.openssh.authorizedKeys.keys = [
    "AAAAB3NzaC1yc2EAAAADAQABAAABgQCNZZVhA1VenxOFIIu9FffKhP9VhliKVxS/P0Z6OjU4X3gb6qHXia0SIwBW2bge0uJXynvgZvjEYpziG2wbpBjqimUCQB5DCzL5eQlTyLrhMIhnUz9yblG2b10pS6TgJSgUkIDytHAVtUxjYj/KJMcBZSu/EtmPGuhbFjCK7wagtLutu/P6uGuq7kqreOIy3fK6q4SEej5//xqxjuPBpULKkTtJyOYs/VsNjN2xNp4mt69+Q0RE2P+9jNJjtPtrZtMa5jtGNH7hAiNeeeb8gA3HvTrpuX/LENrG2/FPCGv7gamLW5Bxjb1mZncLKukzuceIma69KndSM+GZMJC4Z0QSQ6yPq6NCLA0RCf0fQM/Xi8BS8Z79SGSrQdDLUXMDAFkSEHiOvIsfQ2LucoXo6EEb9p56KUhxgXIRS6aFpo6oXFub2GleyqTPL04Q8BzgeiHCBeBN6ITCrAfwz45qJ9jt9vxvdvhbsMimmrIOilmoGsXgC4hBjJY8kjmj06vA880= root@truenas"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGQ+MKzP6XyJfJ/UX/lLkgxuVdF/lBZw2Pynhyn8pBnP ipadsshkey"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILxWxbeAk3VSguxZl9MzZ93ztk3SgwlRKs94TzE6Cjzm iPhonekey"

  ];

  ###########################################
  ## Raid Setup (zfs mirror boot+root via disko; data pool imported manually, see ./modules/disko-config.nix)
  ###########################################

  # required for zfs pools to auto-import at boot; must be 8 hex chars
  # and unique per machine (not shared with any other host/clone).
  networking.hostId = "a1b2c3d4";

  boot.supportedFilesystems = [ "zfs" ];
  boot.zfs.forceImportRoot = false;

  boot.loader.efi.canTouchEfiVariables = false;
  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    efiInstallAsRemovable = true;
    zfsSupport = true;
    # disko auto-adds each disk here because of its EF02 (bios_boot) partition,
    # which makes grub.nix inject an extra mirroredBoots entry that tries to
    # install EFI grub into the global efiSysMountPoint ("/boot", not a real
    # ESP). Our own mirroredBoots entries in disko-config.nix already cover
    # both the BIOS and EFI installs per disk, so drop the auto-added list.
    devices = lib.mkForce [ ];
  };

  services.zfs = {
    autoScrub.enable = true;
    trim.enable = true;
  };

  boot.zfs.extraPools = [ "DataDumpster" ];
}

# ── Before (on TrueNAS) ──
# if any datasets are encrypted, download the keys first
# Storage -> Export/Disconnect DataDumpster (do NOT tick "destroy data")
# shut down and unplug the data disks so disko can't touch them

# ── Installer (NixOS minimal ISO) ──
# ip a                       # real interface name, put it in networking.interfaces
# ls -l /dev/disk/by-id      # usb stick ids, put them in disko-config.nix

# nix-shell -p git --run "git clone https://github.com/Java-Coffee1/Nix-Config.git /root/Nix-Config"

# sudo nix --extra-experimental-features "nix-command flakes" run github:nix-community/disko -- --mode destroy,format,mount --flake /root/Nix-Config#nas-nixos-btw

# nixos-generate-config --no-filesystems --root /mnt --show-hardware-config > /root/Nix-Config/hosts/nas-nixos-btw/hardware-configuration.nix
# uncomment ./hardware-configuration.nix in imports, then:
# git -C /root/Nix-Config add hosts/nas-nixos-btw/hardware-configuration.nix

# nixos-install --no-root-passwd --flake /root/Nix-Config#nas-nixos-btw
# nixos-enter --root /mnt -c "passwd javi"
# zpool export -a
# reboot

# ── After first boot ──
# shut down, plug the data disks back in, boot
# sudo zpool import -d /dev/disk/by-id DataDumpster
# from now on boot.zfs.extraPools imports it on every boot