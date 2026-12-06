{ ... }:
let
  # the two USB sticks the system boots from
  kingstonUsb = "/dev/disk/by-id/usb-Kingston_DataTraveler_3.0_E0D55EA573F216B0794E0AE3-0:0";
  genericUsb = "/dev/disk/by-id/usb-_USB_DISK_3.0_070189C0B51EB569-0:0";

  mkMirroredBootUsb = device: {
    type = "disk";
    inherit device;
    content = {
      type = "gpt";
      partitions = {
        # space for grub on legacy BIOS boot
        bios_boot = {
          type = "EF02";
          size = "1M";
          priority = 0;
        };
        # EFI partition, one per stick, grub gets installed to each
        ESP = {
          type = "EF00";
          size = "500M";
          priority = 1;
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot/efis/${baseNameOf device}";
            mountOptions = [
              "umask=0077"
              "nofail"
            ];
          };
        };
        # half of the mirrored /boot pool
        boot = {
          size = "2G";
          priority = 2;
          content = {
            type = "zfs";
            pool = "bpool";
          };
        };
        # half of the mirrored / pool
        root = {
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
      boot-usb-kingston = mkMirroredBootUsb kingstonUsb;
      boot-usb-generic = mkMirroredBootUsb genericUsb;
    }; # end of disk

    zpool = {
      # bpool = /boot, mirrored across both boot USBs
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

      # rpool = / and /nix, mirrored across both boot USBs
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

  # install grub to both sticks so either one can boot on its own
  boot.loader.grub.mirroredBoots = [
    {
      devices = [ kingstonUsb ];
      path = "/boot";
      efiSysMountPoint = "/boot/efis/${baseNameOf kingstonUsb}";
    }
    {
      devices = [ genericUsb ];
      path = "/boot";
      efiSysMountPoint = "/boot/efis/${baseNameOf genericUsb}";
    }
  ];
}
