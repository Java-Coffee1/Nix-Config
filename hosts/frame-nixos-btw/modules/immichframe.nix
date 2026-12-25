{ config, ... }:
{
  # The Immich API key has to be minted by hand in the Immich admin UI
  # (photos.jv.ax -> Account Settings -> API Keys) - agenix just carries
  # the value, it can't create one. secrets/frame-nixos-btw/immichframe-api-key.age
  # currently holds a placeholder; replace it once the real key exists.
  age.secrets.immichframe-api-key = {
    file = ../../../secrets/frame-nixos-btw/immichframe-api-key.age;
    # agenix defaults to root:root 0400, but the immichframe image runs as
    # UID 1000 (and pulls `:latest`, so that UID isn't even guaranteed to
    # stay put) - it can't read the bind-mounted secret otherwise, which
    # crash-loops the container ("Access to the path ... is denied").
    mode = "0444";
  };

  # Tanya's Immich account, minted the same way under her own login -
  # secrets/frame-nixos-btw/tanya-api-key.age currently holds a placeholder;
  # replace it once the real key exists.
  age.secrets.tanya-api-key = {
    file = ../../../secrets/frame-nixos-btw/tanya-api-key.age;
    mode = "0444";
  };

  # OpenWeatherMap key for the weather widget - sign up for a free key at
  # openweathermap.org/api, then: cd secrets && AGENIX_RULES=./agenix-rules.nix
  # agenix -e frame-nixos-btw/weather-api-key.age. Unlike the Immich key,
  # Settings.yml has no file-indirection for WeatherApiKey, so this stays
  # root:root 0400 - only the preStart script below (running as root)
  # reads it, to assemble the real Settings.yml at container start instead
  # of baking the key into the world-readable Nix store.
  age.secrets.weather-api-key.file = ../../../secrets/frame-nixos-btw/weather-api-key.age;

  virtualisation.docker.enable = true;
  virtualisation.oci-containers.backend = "docker";

  # Config is mounted read-only with IMMICHFRAME_CONFIG_SOURCE=file so
  # Settings.yml (not the admin UI) stays the source of truth on every
  # rebuild - no first-run wizard, no settings DB to drift from this file.
  virtualisation.oci-containers.containers.immichframe = {
    image = "ghcr.io/immichframe/immichframe:latest";
    # "always" meant a ghcr.io registry round-trip on every single boot -
    # a real chunk of the ~1min black screen. "missing" only pulls if the
    # image isn't already cached locally; update manually (docker pull)
    # when a new version is actually wanted.
    pull = "missing";
    environment = {
      TZ = "America/Vancouver";
      IMMICHFRAME_CONFIG_SOURCE = "file";
    };
    volumes = [
      "/run/immichframe/Settings.yml:/app/Config/Settings.yml:ro"
      "${config.age.secrets.immichframe-api-key.path}:/run/secrets/immich-api-key:ro"
      "${config.age.secrets.tanya-api-key.path}:/run/secrets/tanya-api-key:ro"
    ];
    ports = [ "127.0.0.1:8080:8080" ];
  };

  # This box's RTC doesn't hold the correct time across a power cycle (no
  # CMOS battery), so it boots thinking it's years in the past until NTP
  # catches up - long enough for ghcr.io's TLS cert to look "not yet
  # valid" and fail the image pull. time-sync.target alone *looked* like
  # a fix but isn't one: it's reached as soon as systemd-timesyncd starts,
  # not once it's actually synced, so this still raced a multi-year-wrong
  # clock into the TLS check on a real cold boot (confirmed via journalctl
  # - same cert error, same bogus 2024 timestamp, right after this "fix").
  # Polling NTPSynchronized directly in preStart is the actual guarantee.
  # startLimitIntervalSec=0 stays as a safety net regardless.
  systemd.services.docker-immichframe = {
    after = [ "time-sync.target" ];
    wants = [ "time-sync.target" ];
    startLimitIntervalSec = 0;

    # Settings.yml is assembled here (not pkgs.writeText) so the weather
    # API key only ever touches a root-only-readable runtime path, never
    # the Nix store or git history. North Vancouver: 49.3200,-123.0724.
    preStart = ''
      tries=0
      while [ "$(${config.systemd.package}/bin/timedatectl show -p NTPSynchronized --value)" != "yes" ]; do
        tries=$((tries + 1))
        if [ "$tries" -ge 120 ]; then
          echo "NTP never confirmed sync after 120s, proceeding anyway" >&2
          break
        fi
        sleep 1
      done

      mkdir -p /run/immichframe
      cat > /run/immichframe/Settings.yml <<SETTINGS_EOF
      General:
        BaseFontSize: "32px"
        WeatherApiKey: "$(cat ${config.age.secrets.weather-api-key.path})"
        WeatherLatLong: "49.3200,-123.0724"
        UnitSystem: "metric"
      Accounts:
        - ImmichServerUrl: "https://photos.jv.ax"
          ApiKeyFile: "/run/secrets/immich-api-key"
        - ImmichServerUrl: "https://photos.jv.ax"
          ApiKeyFile: "/run/secrets/tanya-api-key"
      SETTINGS_EOF
      chmod 0444 /run/immichframe/Settings.yml
    '';
  };
}
