{ pkgs, ... }:

{
  imports = [ ./apps/neovim.nix ];
  environment.systemPackages = with pkgs; [
    wget
    curl
    htop

    ripgrep # find packages # use rg
    fastfetch
    unzip
    busybox
    python3
    dig
    tmux
    btop
    openssl
    eza
    man

    cargo
    rustc
    rust-analyzer # LSP for neovim
    clippy # linter
    rustfmt # formatter
    alsa-lib
  ];
}
