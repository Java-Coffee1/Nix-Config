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
      # Authentik runs in a Docker container, so unix-socket peer auth (how
      # every other app in this repo talks to postgres) isn't reachable -
      # listen on the authentik-net docker bridge gateway too (see
      # modules/authentik.nix), on top of the usual loopback-only default.
      # Deliberately not "*"/enableTCPIP - this must stay off the LAN.
      listen_addresses = lib.mkForce "localhost,172.30.0.1";
    };
    # md5 over that same bridge, scoped to just the authentik db/user.
    authentication = lib.mkAfter ''
      host authentik_db authentik 172.30.0.0/24 md5
    '';

    # Creates the role and empty database, but NOT the password or
    # ownership - NixOS deliberately has no way to declare a plaintext (or
    # even hashed) password here without it ending up in the Nix store. One
    # time, after first boot:
    #   sudo -u postgres psql -c "ALTER ROLE authentik WITH PASSWORD '...';"
    #   sudo -u postgres psql -c "ALTER DATABASE authentik_db OWNER TO authentik;"
    # then put that same password in
    # secrets/authentik-nixos-btw/authentik-docker-postgres-password.age.
    ensureDatabases = [ "authentik_db" ];
    ensureUsers = [ { name = "authentik"; } ];
  };

  # Postgres listening on the bridge gateway still needs the nixos firewall
  # opened on that interface (Docker's own iptables rules handle container
  # <-> container traffic, but this is a host service, not a container).
  networking.firewall.interfaces."br-authentik".allowedTCPPorts = [ 5432 ];
}
