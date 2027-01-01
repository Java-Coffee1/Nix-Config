{ pkgs, ... }:

{
  imports = [ ./apps/neovim.nix ];

  # Stop pulling "doc" outputs into every host's closure: it's rarely
  # browsed and any package's docs build can break independently of
  # this config (e.g. python3.14's Sphinx docs currently fail upstream
  # with a missing tools/static/search_scorer.js asset).
  documentation.doc.enable = false;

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
