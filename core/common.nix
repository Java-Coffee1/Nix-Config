{ config, lib, ... }:

{
  environment.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    QT_QPA_PLATFORMTHEME = "qt6ct";
    XCURSOR_THEME = "Bibata-Modern-Classic";
    XCURSOR_SIZE = "24";
  };
  # oh-my-zsh
  programs.zsh.ohMyZsh = {
    enable = true;
    theme = "lukerandall";
    plugins = [ "git" ];
  };
  programs.zsh.autosuggestions.enable = true;

  ## javi's personal zsh aliases/functions, opt-in per user via javi.inheritShell
  ## (the matching vim/nvim dotfiles are wired up in each user's own home.nix,
  ## since hjem.users.<name>.files has to name the specific user)
  environment.shellAliases = lib.mkIf config.javi.inheritShell {
    vim = "nvim";
    vi = "nvim";
    s = "kitten ssh";
    fw-switch = "nh os switch ~/Nix-Config -H fw-nixos-btw";
    fw-rollback = "nh os rollback";

    lab-build = "rbuild lab";
    lab-switch = "rswitch lab";
    lab-rollback = "rrollback lab";
    lab = "rshell lab";

    iso-switch = "rswitch iso";

    bot-shelly = "ssh -t -- agent@savm.shelvacu.com tmux new-session -A -s main";
    bot-c = "ssh -p 2700 -t -- javi@ssh.javamurray.com tmux new-session -A -s claude";
    bot-p = "ssh -p 2700 -t -- javi@ssh.javamurray.com tmux new-session -A -s pi";

    btw = "echo I use nixos, btw";
    shell = "echo wow ur such an alies";
  };

  # yazi: launch with `y`, quit with q to cd into the last dir (Q quits without cd)
  programs.zsh.interactiveShellInit = lib.mkIf config.javi.inheritShell ''
    function y() {
      local tmp cwd; tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
      command yazi "$@" --cwd-file="$tmp"
      IFS= read -r -d ''' cwd < "$tmp"
      [ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd" || builtin true
      command rm -f -- "$tmp"
    }

    # Remote NixOS hosts, keyed by short name: "fqdn:ip:port[:remote-dir]"
    # Add a host here and rbuild/rswitch/rrollback/rshell work on it for free.
    typeset -gA NIX_HOSTS
    NIX_HOSTS=(
      lab "homelab-nixos-btw:ssh.javamurray.com:2600:/homelab"
      iso "linux-iso-btw:10.10.1.105:22"
      code "code-nixos-btw:ssh.javamurray.com:2700"
      email "email-nixos-btw:23.130.212.203:22"
      nas "nas-nixos-btw:10.10.1.101:22"
      game "game-nixos-btw:10.10.1.200:22"
      sso "sso-nixos-btw:10.10.1.150:22"
      frame "frame-nixos-btw:10.25.25.50:22"
    )

    function _nix_host() {
      local short=$1
      local entry=$NIX_HOSTS[$short]
      if [[ -z $entry ]]; then
        echo "unknown host '$short', known hosts: ''${(k)NIX_HOSTS}" >&2
        return 1
      fi
      local -a fields
      fields=(''${(s/:/)entry})
      NIX_HOST_FQDN=$fields[1]
      NIX_HOST_IP=$fields[2]
      NIX_HOST_PORT=$fields[3]
      NIX_HOST_DIR=$fields[4]
    }

    function rbuild() {
      _nix_host $1 || return 1
      NIX_SSHOPTS="-p $NIX_HOST_PORT" nh os build ~/Nix-Config -H "$NIX_HOST_FQDN" --target-host "javi@$NIX_HOST_IP"
    }

    function rswitch() {
      _nix_host $1 || return 1
      NIX_SSHOPTS="-p $NIX_HOST_PORT" nh os switch ~/Nix-Config -H "$NIX_HOST_FQDN" --target-host "javi@$NIX_HOST_IP" --elevation-strategy passwordless
    }

    function rrollback() {
      _nix_host $1 || return 1
      ssh -p "$NIX_HOST_PORT" -t "javi@$NIX_HOST_IP" 'sudo nixos-rebuild switch --rollback'
    }

    function rshell() {
      _nix_host $1 || return 1
      if [[ -n $NIX_HOST_DIR ]]; then
        ssh -p "$NIX_HOST_PORT" -t "javi@$NIX_HOST_IP" "cd $NIX_HOST_DIR && exec \$SHELL -l"
      else
        ssh -p "$NIX_HOST_PORT" -t "javi@$NIX_HOST_IP"
      fi
    }
  '';
}
