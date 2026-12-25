{
  inputs,
  config,
  pkgs,
  lib,
  ...
}:

{
  imports = [
    ../options.nix
    ../common.nix
  ];

  ## javi's own machines get the full personal setup; see javi.inheritShell
  ## in ../options.nix for what this pulls in (zsh aliases/functions live in
  ## ../common.nix, vim/nvim dotfiles are linked below).
  javi.inheritShell = true;

  hjem.users.javi = {
    user = "javi";
    directory = "/home/javi";

    packages = [ pkgs.bibata-cursors ];

    files = lib.mkMerge [
      ## Vim/Neovim, opt-in via javi.inheritShell
      (lib.mkIf config.javi.inheritShell {
        ".vimrc".source = ./dotfiles/vim/vimrc;
        ".vim".source = ./dotfiles/vim;

        ".config/nvim".source = ./dotfiles/nvim;
      })

      ## GUI only
      (lib.mkIf config.javi.isGui {
        ## Hyprland configuration files
        ".config/hypr/hyprland.lua".source = ./dotfiles/hyprland/hyprland.lua;
        ".config/hypr/keybindings.lua".source = ./dotfiles/hyprland/keybindings.lua;
        ".config/hypr/var.lua".source = ./dotfiles/hyprland/var.lua;
        ".config/hypr/windows_and_workspaces.lua".source = ./dotfiles/hyprland/windows_and_workspaces.lua;

        ## Wallaper
        ".config/hypr/wallpaper1.png".source = inputs.wallpapers;
        "wallpapers".source = inputs.wallpapers;
        ## Kitty
        ".config/kitty/kitty.conf".source = ./dotfiles/kitty/kitty.conf;
        ".config/kitty/themes/carbonfox".source = ./dotfiles/kitty/carbonfox.conf;

        ## Zsh (real config is programs.zsh above, this just stops the new-user prompt)
        ".zshrc".text = "# zsh is configured in Nix-Config/home/javi/home.nix\n";

        # yazi
        ".config/yazi/keymap.toml".source = ./dotfiles/yazi/keymap.toml;
        ".config/yazi/theme.toml".source = ./dotfiles/yazi/theme.toml;
        ".config/yazi/yazi.toml".source = ./dotfiles/yazi/yazi.toml;
        ".config/yazi/plugins/mount.yazi".source = "${inputs.yazi-plugins}/mount.yazi";

        ## Kvantum
        ".config/Kvantum".source = ./dotfiles/kvantum;

        ## Vs Code
        ".config/Code/User/settings.json".text = builtins.toJSON {
          "editor.fontSize" = 18;
          "editor.fontFamily" = "'GeistMono Nerd Font Mono', monospace";
          "terminal.integrated.fontSize" = 14;
          "window.zoomLevel" = 1;
          "platformio-ide.useBuiltinPython" = false;
          "python.languageServer" = "Pylance";
          "C_Cpp.intelliSenseEngine" = "default";
          "nix.enableLanguageServer" = true;
          "nix.serverPath" = "nixd";
          "telemetry.telemetryLevel" = "off";
          "update.mode" = "none";
          "extensions.autoUpdate" = false;
          "extensions.autoCheckUpdates" = false;
          "chat.disableAIFeatures" = true;
          "editor.inlineSuggest.enabled" = false;
        };

        ## KDE color scheme matching the active Kvantum theme, so Dolphin's
        ## own KColorScheme palette (file labels, panels) isn't just whatever
        ## Qt falls back to — see ~/.config/dolphinrc [UiSettings] ColorScheme
        ".local/share/color-schemes/OrchisDark.colors".source =
          ./dotfiles/dolphin/color-schemes/OrchisDark.colors;

        ## cursor theme
        ".icons/default/index.theme".text = ''
          [Icon Theme]
          Name=Default
          Inherits=Bibata-Modern-Classic
        '';

        ".config/gtk-3.0/settings.ini".text = ''
          [Settings]
          gtk-cursor-theme-name=Bibata-Modern-Classic
          gtk-cursor-theme-size=24
        '';

        ## qt theming
        ".config/qt5ct/qt5ct.conf" = {
          generator = (pkgs.formats.ini { }).generate "qt5ct.conf";
          value = {
            Appearance = {
              style = "kvantum";
              icon_theme = "Papirus-Dark";
              custom_palette = false;
              standard_dialogs = "default";
            };
          };
        };

        ".config/qt6ct/qt6ct.conf" = {
          generator = (pkgs.formats.ini { }).generate "qt6ct.conf";
          value = {
            Appearance = {
              style = "kvantum";
              icon_theme = "Papirus-Dark";
              custom_palette = false;
              standard_dialogs = "default";
            };
          };
        };

        ## hypridle
        ".config/hypr/hypridle.conf".text = ''
          general {
              lock_cmd = sh -c 'playerctl -a pause; noctalia msg session lock'
              before_sleep_cmd = sh -c 'playerctl -a pause; noctalia msg session lock'
              after_sleep_cmd = hyprctl dispatch dpms on
          }

          listener {
              timeout = 600
              on-timeout = hyprctl dispatch dpms off
              on-resume = hyprctl dispatch dpms on
          }

          listener {
              timeout = 900
              on-timeout = systemctl suspend
          }
        '';
      }) # end of gui files
    ]; # end of files
    systemd.services.hypridle = {
      description = "Hypridle idle daemon";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        ExecStart = "${pkgs.hypridle}/bin/hypridle";
        Restart = "on-failure";
      };
    };

    systemd.services.swayosd = {
      description = "Volume/backlight OSD indicator";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        ExecStart = "${pkgs.swayosd}/bin/swayosd-server";
        Restart = "on-failure";
      };
    };
  }; # end of hjem users
}
