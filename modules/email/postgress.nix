{ pkgs, lib, ... }:

let
  hostDataDir = "/homelab/stalwart-postgres";
in 
{
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_18;
    identMap = ''
      postgres root postgres
    '';
    initdbArgs = [ "--data-checksums" ];
    enableTCPIP = false;
    settings.port = 5432;
    dataDir = hostDataDir;
    settings = {
      timezone = "America/Vancouver";
      log_timezone = "America/Vancouver";
    };
    ensureDatabases = [ "mail-data" ];
    ensureUsers = [
      { name = "stalwart"; }
    ];
    authentication = lib.mkOverride 10 ''
      #type database DBuser auth-method
      local all      all    trust
    '';
  };
  systemd.services.postgresql-setup.script = lib.mkAfter ''
    psql -d mail-data -tAc 'GRANT CREATE ON SCHEMA public TO "stalwart";'
  '';
  systemd.tmpfiles.settings."00-stalwart-data"."${hostDataDir}".d = {
    user = "postgres";
    group = "postgres";
    mode = "770";
  };
}
