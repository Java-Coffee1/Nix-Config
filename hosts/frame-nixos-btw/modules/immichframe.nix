{ config, pkgs, ... }:
let
  settingsFile = pkgs.writeText "immichframe-settings.yml" ''
    Accounts:
      - ImmichServerUrl: "https://photos.jv.ax"
        ApiKeyFile: "/run/secrets/immich-api-key"
  '';
in
{
  # The Immich API key has to be minted by hand in the Immich admin UI
  # (photos.jv.ax -> Account Settings -> API Keys) - agenix just carries
  # the value, it can't create one. secrets/frame-nixos-btw/immichframe-api-key.age
  # currently holds a placeholder; replace it once the real key exists.
  age.secrets.immichframe-api-key.file = ../../../secrets/frame-nixos-btw/immichframe-api-key.age;

  virtualisation.docker.enable = true;
  virtualisation.oci-containers.backend = "docker";

  # Config is mounted read-only with IMMICHFRAME_CONFIG_SOURCE=file so
  # Settings.yml (not the admin UI) stays the source of truth on every
  # rebuild - no first-run wizard, no settings DB to drift from this file.
  virtualisation.oci-containers.containers.immichframe = {
    image = "ghcr.io/immichframe/immichframe:latest";
    pull = "always";
    environment = {
      TZ = "America/Vancouver";
      IMMICHFRAME_CONFIG_SOURCE = "file";
    };
    volumes = [
      "${settingsFile}:/app/Config/Settings.yml:ro"
      "${config.age.secrets.immichframe-api-key.path}:/run/secrets/immich-api-key:ro"
    ];
    ports = [ "127.0.0.1:8080:8080" ];
  };
}
