{
  lib,
  pkgs,
  config,
  ...
}:

let
  cfg = config.services.forgejo;
  srv = cfg.settings.server;

  # https://draculatheme.com/forgejo
  draculaThemeVariants = [
    "dracula"
    "alucard"
    "draculalucard"
  ];
  draculaTheme = pkgs.fetchFromGitHub {
    owner = "dracula";
    repo = "forgejo";
    rev = "2df41159480f91a261e56f433b399738153b7da6";
    sha256 = "0lif5myf8s05lk2rgy2qv1i8w3gxg2msx0pfxh96g1xyggsb33y7";
  };
in
{
  services.forgejo = {
    enable = true;
    stateDir = "/homelab/forgejo";
    database.type = "postgres";
    lfs.enable = true;
    settings = {
      server = {
        DOMAIN = "git.jv.ax";
        ROOT_URL = "https://${srv.DOMAIN}/";
        HTTP_PORT = 3005;
      };

      service.DISABLE_REGISTRATION = false;
      actions = {
        ENABLED = true;
        DEFAULT_ACTIONS_URL = "github";
      };

      mailer = {
        ENABLED = true;
        PROTOCOL = "smtp";
        SMTP_ADDR = "127.0.0.1";
        SMTP_PORT = 2525;
        FROM = "noreply@jv.ax";
      };

      ui.THEMES = lib.concatStringsSep "," (
        [
          "forgejo-auto"
          "forgejo-light"
          "forgejo-dark"
          "gitea-auto"
          "gitea-light"
          "gitea-dark"
        ]
        ++ draculaThemeVariants
      );
    };
  };

  systemd.tmpfiles.rules =
    let
      cssDir = "${cfg.customDir}/public/assets/css";
    in
    [
      "d ${cfg.customDir}/public 0750 forgejo forgejo -"
      "d ${cfg.customDir}/public/assets 0750 forgejo forgejo -"
      "d ${cssDir} 0750 forgejo forgejo -"
    ]
    ++ map (
      name: "L+ ${cssDir}/theme-${name}.css - - - - ${draculaTheme}/theme/theme-${name}.css"
    ) draculaThemeVariants;
}
