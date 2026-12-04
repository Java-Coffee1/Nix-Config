{
  # Webmail front-end for Stalwart (moved from the email-nixos-btw VPS, which
  # still runs Stalwart itself - this just talks to it over JMAP at mail.jv.ax).
  virtualisation.oci-containers.backend = "docker";

  virtualisation.oci-containers.containers.bulwark = {
    image = "ghcr.io/bulwarkmail/webmail:1.22.0";
    pull = "always";
    environment = {
      HOSTNAME = "0.0.0.0";
      PORT = "3000";
      JMAP_SERVER_URL = "https://mail.jv.ax";
    };
    ports = [ "127.0.0.1:8092:3000" ];
    volumes = [ "/homelab/bulwark:/app/data" ];
    extraOptions = [
      "--health-cmd=wget --no-verbose --tries=1 --spider http://127.0.0.1:3000/api/health || exit 1"
      "--health-interval=30s"
      "--health-timeout=5s"
      "--health-retries=3"
      "--health-start-period=10s"
    ];
  };

  systemd.tmpfiles.settings."00-homelab"."/homelab/bulwark".d = {
    user = "root";
    group = "homelab-admin";
    mode = "770";
  };
}
