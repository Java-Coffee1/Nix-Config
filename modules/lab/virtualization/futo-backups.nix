{
  virtualisation.oci-containers.backend = "docker";

  virtualisation.oci-containers.containers.futo-backups = {
    image = "ghcr.io/futo-org/backups/standalone:v1";
    pull = "always";
    environment = {
      TZ = "America/Vancouver";
      # The image defaults to a linuxserver-style PUID/PGID=1000 process,
      # but /homelab/futo-backups/* below is root:homelab-admin like every
      # other service dir here - run it as root instead of chowning things
      # to match a container-internal UID.
      PUID = "0";
      PGID = "0";
    };
    volumes = [
      "/homelab/futo-backups/data:/data"
      "/homelab/futo-backups/cache:/cache"
      # Same library lazy-scripts/lab/immich-backup.nix borgs locally -
      # this gives it an off-site (FUTO cloud) copy too.
      "/homelab/nfs/data-dumpster/immich:/source/immich:ro"
    ];
    ports = [ "127.0.0.1:22676:22676" ];
    extraOptions = [ "--tmpfs=/tmp:size=1g" ];
  };

  # Immich's library lives on NFS - don't let the container start (and try
  # to read an empty /source/immich) before that mount is actually up.
  systemd.services.docker-futo-backups.unitConfig.RequiresMountsFor = [
    "/homelab/nfs/data-dumpster/immich"
  ];

  systemd.tmpfiles.settings."00-homelab"."/homelab/futo-backups".d = {
    user = "root";
    group = "homelab-admin";
    mode = "770";
  };
  systemd.tmpfiles.settings."00-homelab"."/homelab/futo-backups/data".d = {
    user = "root";
    group = "homelab-admin";
    mode = "770";
  };
  systemd.tmpfiles.settings."00-homelab"."/homelab/futo-backups/cache".d = {
    user = "root";
    group = "homelab-admin";
    mode = "770";
  };

  # First run needs the web UI (link a FUTO account, pick what to back up)
  # - backups.jv.ax -> 127.0.0.1:22676, same letsencrypt/traefik pattern as
  # every other container here. Needs a DNS record if backups.jv.ax isn't
  # already covered by a wildcard.
  services.traefik.dynamicConfigOptions.http = {
    routers.futo-backups = {
      rule = "Host(`backups.jv.ax`)";
      entryPoints = [ "https-web" ];
      service = "futo-backups";
      tls.certResolver = "letsencrypt";
    };
    services.futo-backups.loadBalancer.servers = [ { url = "http://127.0.0.1:22676"; } ];
  };
}
