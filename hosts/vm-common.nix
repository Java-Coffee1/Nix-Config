{ lib, config, ... }:

# Shared network/boot layout for guests on the homelab's 10.10.1.0/24 VLAN:
# GRUB on /dev/sda, a static address on the ens18 (virtio-net) interface,
# and the VLAN's gateway/nameservers. Each host just sets vmStaticIP.
{
  options.networking.vmStaticIP = lib.mkOption {
    type = lib.types.str;
    description = "Static IPv4 address for this host's ens18 interface.";
  };

  config = {
    boot.loader.grub.enable = lib.mkDefault true;
    boot.loader.grub.device = lib.mkDefault "/dev/sda";

    networking = {
      useDHCP = false;
      interfaces.ens18 = {
        useDHCP = false;
        ipv4.addresses = [
          {
            address = config.networking.vmStaticIP;
            prefixLength = 24;
          }
        ];
      };

      defaultGateway = "10.10.1.1";

      nameservers = [
        "10.1.2.10"
        "1.1.1.1"
        "8.8.8.8"
      ];
    };
  };
}
