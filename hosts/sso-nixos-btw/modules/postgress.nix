{ pkgs, lib, ... }:

let
  hostDataDir = "/homelab/authentik-postgres";
in
{
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_18;
    identMap = ''
      postgres root postgres
    '';
    initdbArgs = [ "--data-checksums" ];
    settings.port = 5432;
    dataDir = hostDataDir;
    settings = {
      timezone = "America/Vancouver";
      log_timezone = "America/Vancouver";
      listen_addresses = lib.mkForce "localhost,172.30.0.1";
    };
    ensureDatabases = [ "authentik_db" ];
    ensureUsers = [ { name = "authentik"; } ];
    authentication = lib.mkAfter ''
      host authentik_db authentik 172.30.0.0/24 md5
    '';
  };

  systemd.tmpfiles.settings."00-authentik-postgres-data"."${hostDataDir}".d = {
    user = "postgres";
    group = "postgres";
    mode = "750";
  };
  networking.firewall.interfaces."br-authentik".allowedTCPPorts = [ 5432 ];
  systemd.services.postgresql = {
    after = [ "docker-network-authentik.service" ];
    requires = [ "docker-network-authentik.service" ];
  };
}
