{ ... }:

{
  virtualisation.oci-containers.backend = "docker";

  virtualisation.oci-containers.containers.pterodactyl-wings = {
    image = "ghcr.io/pterodactyl/wings:latest";
    pull = "always";
    environment = {
      TZ = "America/Vancouver";
    };
    volumes = [
      "/var/run/docker.sock:/var/run/docker.sock"
      "/homelab/pterodactyl/wings/etc:/etc/pterodactyl"
      "/homelab/pterodactyl/wings/data:/var/lib/pterodactyl"
      "/homelab/pterodactyl/wings/logs:/var/log/pterodactyl"
      "/homelab/pterodactyl/wings/tmp:/tmp/pterodactyl"
      "/etc/ssl/certs:/etc/ssl/certs:ro"
    ];
    extraOptions = [ "--cap-add=SYS_ADMIN" ];
    # bound on the LAN address, same reasoning as the panel container in panel.nix
    ports = [
      "0.0.0.0:8080:8080" # wings API
      "0.0.0.0:2022:2022" # SFTP
    ];
  };

  networking.firewall.allowedTCPPorts = [
    8080
    2022
  ];

  systemd.tmpfiles.settings."00-pterodactyl-wings" = {
    "/homelab/pterodactyl/wings/etc".d = {
      user = "root";
      group = "homelab-admin";
      mode = "770";
    };
    "/homelab/pterodactyl/wings/data".d = {
      user = "root";
      group = "homelab-admin";
      mode = "770";
    };
    "/homelab/pterodactyl/wings/logs".d = {
      user = "root";
      group = "homelab-admin";
      mode = "770";
    };
    "/homelab/pterodactyl/wings/tmp".d = {
      user = "root";
      group = "homelab-admin";
      mode = "770";
    };
  };
}
