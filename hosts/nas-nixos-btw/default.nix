{ ... }:

{
  imports = [
    ../common.nix
    ./hardware-configuration.nix
    ../../modules/default.nix
    ../../modules/apps/git.nix

    ###########################
    ## Storage
    ###########################
    ./modules/nfs-server.nix
  ];

  ###########################
  ## Networking
  ###########################

  networking = {
    useDHCP = false; # Disable global DHCP
    interfaces.ens18 = {
      useDHCP = false; # Disable DHCP on this specific interface
      ipv4.addresses = [
        {
          address = "10.10.1.101"; # Your desired static IP
          prefixLength = 24; # Subnet mask (24 = 255.255.255.0)
        }
      ];
    };

    defaultGateway = "10.10.1.1"; # Your router's IP address

    nameservers = [
      "10.1.2.10"
      "1.1.1.1"
      "8.8.8.8"
    ]; # DNS servers
  };

  ############################################
  ## Users & Security
  ############################################
  users.users.nas-admin = {
    isNormalUser = true;
    group = "nas-admin";
  };
  users.groups.nas-admin = { };

  users.users.nas-admin.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICq8ju6Hc+YoVJnr7+zN0ne2ydYQHkoDKCJE9K8aYRrX java@ghost"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGQ+MKzP6XyJfJ/UX/lLkgxuVdF/lBZw2Pynhyn8pBnP ipadsshkey"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILxWxbeAk3VSguxZl9MzZ93ztk3SgwlRKs94TzE6Cjzm iPhonekey"

  ];

  ###########################################
  ## Boot drive (single disk, plain ext4; DataDumpster zfs pool imported manually, see comments below)
  ###########################################

  networking.hostId = "a1b2c3d4";

  boot.supportedFilesystems = [ "zfs" ];

  boot.loader.grub.enable = true;
  boot.loader.grub.device = "/dev/sda";

  services.zfs = {
    autoScrub.enable = true;
    trim.enable = true;
  };

  boot.zfs.extraPools = [ "DataDumpster" ];
  systemd.enableEmergencyMode = false;
}

# ── Before (on TrueNAS) ──
# if any datasets are encrypted, download the keys first
# Storage -> Export/Disconnect DataDumpster (do NOT tick "destroy data")
# shut down and unplug the data disks so the installer can't touch them

# ── Installer (NixOS minimal ISO) ──
# ip a                       # real interface name, put it in networking.interfaces
# partition/format the new boot drive by hand, e.g.:
#   parted /dev/sda -- mklabel msdos
#   parted /dev/sda -- mkpart primary ext4 1MB 100%
#   mkfs.ext4 -L nixos /dev/sda1
#   mount /dev/disk/by-label/nixos /mnt
# confirm the real device name and update boot.loader.grub.device above if it isn't /dev/sda

# nix-shell -p git --run "git clone https://github.com/Java-Coffee1/Nix-Config.git /root/Nix-Config"

# nixos-generate-config --root /mnt --show-hardware-config > /root/Nix-Config/hosts/nas-nixos-btw/hardware-configuration.nix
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
