{ ... }:
let
  rootUsb1 = "/dev/sda";
  rootUsb2 = "/dev/sdb";
  
  mkRootDisk = device: {
    type = "disk";
    inherit device;
    content = {
      type = "gpt";
      partitions = {
        biosboot = {
          type = "EF02"; # bios-boot partition, for grub's hybrid BIOS boot
          size = "1M";
          priority = 1;
        };
        ESP = {
          type = "EF00";
          size = "500M";
          priority = 2;
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot/efis/${baseNameOf device}";
            mountOptions = [ "umask=0077" ];
          };
        };
        bpool = {
          size = "2G";
          priority = 3;
          content = {
            type = "zfs";
            pool = "bpool";
          };
        };
        rpool = {
          size = "100%";
          priority = 4;
          content = {
            type = "zfs";
            pool = "rpool";
          };
        };
      };
    };
  };
in
{
  disko.devices = {
    disk = {
      root-usb1 = mkRootDisk rootUsb1;
      root-usb2 = mkRootDisk rootUsb2;
    }; # end of disk

    zpool = {
      # grub-compatible boot pool, mirrored across both root-usb disks
      bpool = {
        type = "zpool";
        mode = "mirror";
        options.ashift = "12";
        # restricts pool features to what grub2 can actually read
        options.compatibility = "grub2";
        rootFsOptions = {
          acltype = "posixacl";
          canmount = "off";
          compression = "lz4";
          devices = "off";
          mountpoint = "none";
          xattr = "sa";
        };
        datasets.boot = {
          type = "zfs_fs";
          mountpoint = "/boot";
          options.mountpoint = "legacy";
        };
      };

      # everything else, also mirrored across both root-usb disks
      rpool = {
        type = "zpool";
        mode = "mirror";
        options.ashift = "12";
        rootFsOptions = {
          acltype = "posixacl";
          canmount = "off";
          compression = "zstd";
          dnodesize = "auto";
          normalization = "formD";
          relatime = "on";
          xattr = "sa";
          mountpoint = "none";
        };
        datasets = {
          root = {
            type = "zfs_fs";
            mountpoint = "/";
            options.mountpoint = "legacy";
          };
          nix = {
            type = "zfs_fs";
            mountpoint = "/nix";
            options = {
              mountpoint = "legacy";
              atime = "off";
            };
          };
        };
      };
    };
  };
  boot.loader.grub.mirroredBoots = [
    {
      devices = [ rootUsb1 ];
      path = "/boot";
      efiSysMountPoint = "/boot/efis/${baseNameOf rootUsb1}";
    }
    {
      devices = [ rootUsb2 ];
      path = "/boot";
      efiSysMountPoint = "/boot/efis/${baseNameOf rootUsb2}";
    }
  ];
}
