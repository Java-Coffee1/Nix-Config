{ pkgs, lib, ... }:

{
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_18;
    identMap = ''
      postgres root postgres
    '';
    initdbArgs = [ "--data-checksums" ];
    dataDir = "/homelab/local-database/postgresql";
    settings = {
      timezone = "America/Vancouver";
      log_timezone = "America/Vancouver";
      listen_addresses = lib.mkForce "localhost,172.30.0.1";
    };
    authentication = lib.mkAfter ''
      host authentik_db authentik 172.30.0.0/24 md5
    '';
    ensureDatabases = [ "authentik_db" ];
    ensureUsers = [
      {
        name = "authentik";
        ensureDBOwnership = true;
      }
    ];
  };
  networking.firewall.interfaces."br-authentik".allowedTCPPorts = [ 5432 ];
}
