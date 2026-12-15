{ ... }:

{
  virtualisation.oci-containers.backend = "docker";

  virtualisation.oci-containers.containers.pelican-panel = {
    image = "ghcr.io/pelican/panel:latest";
    pull = "always";
    environment = {
      APP_URL = "https://mc-panel.jv.ax";
      # ships its own Caddy with auto-HTTPS; this disables that since
      # homelab-nixos-btw's Traefik is the one terminating TLS, over the LAN
      BEHIND_PROXY = "true";
      TRUSTED_PROXIES = "10.10.1.170";
      # postgres is a native service on this host (see postgres.nix), reached
      # over the bind-mounted unix socket below rather than TCP - a host
      # starting with "/" tells the pgsql driver to use it as a socket dir
      DB_CONNECTION = "pgsql";
      DB_HOST = "/run/postgresql";
      DB_DATABASE = "panel";
      DB_USERNAME = "pelican";
    };
    volumes = [
      "/homelab/pelican/data:/pelican-data"
      "/homelab/pelican/logs:/var/www/html/storage/logs"
      "/homelab/pelican/plugins:/var/www/html/plugins"
      "/run/postgresql:/run/postgresql"
    ];
    ports = [ "0.0.0.0:8090:80" ];
  };

  systemd.services.docker-pelican-panel.after = [ "postgresql.service" ];
  systemd.services.docker-pelican-panel.requires = [ "postgresql.service" ];

  networking.firewall.allowedTCPPorts = [ 8090 ];

  # mountpoints written into by containers running as their own internal
  # (non-root) UIDs, not members of homelab-admin - see the Pterodactyl
  # permission incident this replaced for the full story. The actual data
  # inside gets locked down by each container's own ownership of its
  # subdirectories.
  systemd.tmpfiles.settings."00-pelican" = {
    "/homelab/pelican/data".d = {
      user = "root";
      group = "root";
      mode = "777";
    };
    "/homelab/pelican/logs".d = {
      user = "root";
      group = "root";
      mode = "777";
    };
    "/homelab/pelican/plugins".d = {
      user = "root";
      group = "root";
      mode = "777";
    };
  };
}
