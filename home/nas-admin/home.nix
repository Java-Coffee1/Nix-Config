{ config, lib, ... }: {
  imports = [
    ../../core/options.nix
    ../../core/common.nix
  ];

  ## set to true to give this user javi's zsh aliases/functions + vim/nvim dotfiles
  javi.inheritShell = true;

  hjem.users.nas-admin = {
    user = "nas-admin";
    directory = "/home/nas-admin";

    files = lib.mkIf config.javi.inheritShell {
      ".vimrc".source = ../javi/dotfiles/vim/vimrc;
      ".vim".source = ../javi/dotfiles/vim;
      ".config/nvim".source = ../javi/dotfiles/nvim;
    };
  };
}
