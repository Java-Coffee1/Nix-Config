{ lib, ... }:

{
  imports = [
    ../common.nix
    ../../modules/default.nix
    ./hardware-configuration.nix

    # ./modules/postgress.nix
    # ./modules/redis.nix
    # ./modules/authentik.nix
  ];
  ########################
  ## Boot
  ########################
  boot.loader.grub.enable = lib.mkDefault true;
  boot.loader.grub.device = lib.mkDefault "/dev/sda";
  boot.loader.grub.useOSProber = true;

  ########################
  ## Networking
  ########################
  networking.networkmanager.enable = true;

  networking = {
    useDHCP = false; # Disable global DHCP
    interfaces.ens18 = {
      useDHCP = false; # Disable DHCP on this specific interface
      ipv4.addresses = [
        {
          # .105 is already linux-iso-btw (see hosts/linux-iso-btw/default.nix
          # and the "iso" entry in home/common.nix's NIX_HOSTS) - .106 is free.
          address = "10.10.1.106";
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
  users.users.javi.extraGroups = [ "networkmanager" ];

  users.users.javi.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINQ2c0GzlVMjV06CS7bWbCaAbzG2+7g5FCg/vClJPe0C" # shel laptop
    "AAAAB3NzaC1yc2EAAAADAQABAAABgQCNZZVhA1VenxOFIIu9FffKhP9VhliKVxS/P0Z6OjU4X3gb6qHXia0SIwBW2bge0uJXynvgZvjEYpziG2wbpBjqimUCQB5DCzL5eQlTyLrhMIhnUz9yblG2b10pS6TgJSgUkIDytHAVtUxjYj/KJMcBZSu/EtmPGuhbFjCK7wagtLutu/P6uGuq7kqreOIy3fK6q4SEej5//xqxjuPBpULKkTtJyOYs/VsNjN2xNp4mt69+Q0RE2P+9jNJjtPtrZtMa5jtGNH7hAiNeeeb8gA3HvTrpuX/LENrG2/FPCGv7gamLW5Bxjb1mZncLKukzuceIma69KndSM+GZMJC4Z0QSQ6yPq6NCLA0RCf0fQM/Xi8BS8Z79SGSrQdDLUXMDAFkSEHiOvIsfQ2LucoXo6EEb9p56KUhxgXIRS6aFpo6oXFub2GleyqTPL04Q8BzgeiHCBeBN6ITCrAfwz45qJ9jt9vxvdvhbsMimmrIOilmoGsXgC4hBjJY8kjmj06vA880= root@truenas"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGQ+MKzP6XyJfJ/UX/lLkgxuVdF/lBZw2Pynhyn8pBnP ipadsshkey"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILxWxbeAk3VSguxZl9MzZ93ztk3SgwlRKs94TzE6Cjzm iPhonekey"

  ];

  ############################################
  ## Dotfiles (this host only)
  ############################################
  hjem.users.javi.files.".tmux.conf".text = ''
    set -g extended-keys on
    set -g extended-keys-format csi-u
    set -g focus-events on
  '';
  programs.git.enable = true;
  programs.git.config = {
    user.name = "bot-javi";
    user.email = "bot-javi@jv.ax";
  };
  hjem.users.javi.files.".pi/agent/settings.json".text = builtins.toJSON {
    # 1.5.0's custom-provider path validates this as an integer and rejects
    # the "disabled" string; use max int32, the same value pi substitutes
    # internally for "no timeout".
    httpIdleTimeoutMs = 2147483647;
    retry.provider.timeoutMs = 2147483647;
  };
  fileSystems."/homelab/nfs/data-dumpster" = {
    device = "10.30.30.101:/mnt/DataDumpster/data-dumpster";
    fsType = "nfs";
    options = [ "defaults" ];
  };
}

# This host hasn't been installed yet - there's no hardware-configuration.nix,
# so the flake won't evaluate for it until you do the same dance as
# nas-nixos-btw (see the bottom of hosts/nas-nixos-btw/default.nix):
#
#   nix-shell -p git --run "git clone https://github.com/Java-Coffee1/Nix-Config.git /root/Nix-Config"
#   nixos-generate-config --root /mnt --show-hardware-config > /root/Nix-Config/hosts/sso-nixos-btw/hardware-configuration.nix
#   git -C /root/Nix-Config add hosts/sso-nixos-btw/hardware-configuration.nix
#   nixos-install --no-root-passwd --flake /root/Nix-Config#sso-nixos-btw
#   nixos-enter --root /mnt -c "passwd javi"
#   reboot
#
# Then, once it's up:
#   - grab its real ssh host key (ssh-keyscan 10.10.1.106, or read
#     /etc/ssh/ssh_host_ed25519_key.pub on the host) and add it to
#     secrets/agenix-rules.nix in place of the "javi only, no host key yet"
#     placeholder, then re-key the secrets below with `agenix -r`.
#   - run lazy-scripts/sso-nixos-btw-secrets-setup.sh, which populates the
#     agenix secrets (see modules/authentik.nix) and prints an ALTER ROLE
#     command to run on the host itself to set the Postgres password.
#     Database ownership doesn't need a manual step - it's declarative
#     (ensureDBOwnership in modules/postgress.nix).
