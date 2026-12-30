{ lib, ... }:
# these is a module that let me choose between things when it comes to is GUI and no Gui do not add anything else here.
{
  options.javi = {
    isGui = lib.mkOption {
      type = lib.types.bool;
      # intentionally no default; must be set
    };

    inheritShell = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Pull in javi's zsh aliases/functions and vim/nvim dotfiles for this user.";
    };
  };

  options.desktop.hyprland.enable = lib.mkEnableOption "Hyprland desktop shell (dotfiles + system config)";

  options.homelab.path = {
    data = lib.mkOption {
      type = lib.types.path;
      default = "/homelab";
      description = "Root for homelab service state.";
    };

    nfs = lib.mkOption {
      type = lib.types.path;
      default = "/homelab/nfs";
      description = "Root of the NFS mounts.";
    };
  };

  options.isNFS = {
    true = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
  };
}
