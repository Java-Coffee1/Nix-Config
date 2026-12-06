{ ... }:
let
  rootUsb1 = "/dev/disk/by-id/usb-Kingston_DataTraveler_3.0_E0D55EA573F216B0794E0AE3-0:0";
  rootUsb2 = "/dev/disk/by-id/usb-_USB_DISK_3.0_070189C0B51EB569-0:0";

  mkRootDisk = device: {
    type = "disk";
    inherit device;
    content = {
      type = "gpt";
      partitions = {
        bios_boot = {
          type = "EF02";
          size = "1M";
          priority = 0;
        };
        ESP = {
          type = "EF00";
          size = "500M";
          priority = 1;
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot/efis/${baseNameOf device}";
            mountOptions = [ "umask=0077" ];
          };
        };
        bpool = {
          size = "2G";
          priority = 2;
          content = {
            type = "zfs";
            pool = "bpool";
          };
        };
        rpool = {
          size = "100%";
          priority = 3;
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
