{ config, ... }:

{
  age.secrets.authentik-docker-redis-password.file = ../../../secrets/sso-nixos-btw/authentik-docker-redis-password.age;

  services.redis.servers."" = {
    enable = true;
    port = 6379;
    # Loopback for anything local, plus the authentik-net docker bridge
    # gateway (see modules/authentik.nix) so the containers can reach it -
    # never the LAN interface. requirePassFile because it's reachable from
    # more than just this host's own loopback now.
    bind = "127.0.0.1 172.30.0.1";
    requirePassFile = config.age.secrets.authentik-docker-redis-password.path;
    settings = {
      maxmemory = "2048mb";
      maxmemory-policy = "allkeys-lru";
      appendonly = true;
    };
  };

  networking.firewall.interfaces."br-authentik".allowedTCPPorts = [ 6379 ];

  # Same reason as postgresql in modules/postgress.nix: 172.30.0.1 doesn't
  # exist until the authentik-net docker bridge is created.
  systemd.services.redis = {
    after = [ "docker-network-authentik.service" ];
    requires = [ "docker-network-authentik.service" ];
  };
}
