{ pkgs, ... }:

{
  # native service (not dockerized) specifically so the same pg_dumpall-based
  # backup pattern as lazy-scripts/lab/postgres-backup.nix can be reused here
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_18;
    dataDir = "/homelab/pelican/postgres";
    enableTCPIP = false;
    # pelican-panel (a docker container) reaches this over the bind-mounted
    # unix socket dir (see panel.nix) rather than TCP - trust is scoped to
    # just the pelican role/panel db, not a blanket local trust rule
    authentication = ''
      local panel pelican trust
    '';
    initialScript = pkgs.writeText "pelican-init.sql" ''
      CREATE ROLE pelican WITH LOGIN;
      CREATE DATABASE panel OWNER pelican;
    '';
  };

  # default RuntimeDirectoryMode for /run/postgresql is group-postgres-only,
  # which the container's internal (non-root, non-postgres-group) UID can't
  # traverse - same permission wall hit twice already elsewhere on this host
  systemd.services.postgresql.serviceConfig.RuntimeDirectoryMode = "0777";

  # dataDir has to exist before the service's mount namespacing even starts -
  # systemd fails at the NAMESPACE step (not postgres's own preStart) if it's missing
  systemd.tmpfiles.settings."00-pelican-postgres"."/homelab/pelican/postgres".d = {
    user = "postgres";
    group = "postgres";
    mode = "700";
  };
}
