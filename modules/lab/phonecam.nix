{ inputs, config, ... }:

{
  age.secrets.phonecam-hash.file = ../../secrets/homelab-nixos-btw/phonecam-hash.age;
  imports = [ inputs.phonecam.nixosModules.default ];
  services.phonecam = {
    enable = true;
    port = 8095; # listens on 127.0.0.1
    passwordHashFile = config.age.secrets.phonecam-hash.path;
    tracker.enable = true;
    dataDir = "/homelab/phonecam";
  };
  services.traefik.dynamicConfigOptions.http = {
    routers.phonecam = {
      rule = "Host(`cam.jv.ax`)";
      entryPoints = [ "https-web" ];
      service = "phonecam";
      tls.certResolver = "letsencrypt";
    };
    services.phonecam.loadBalancer.servers = [ { url = "http://127.0.0.1:8095"; } ];
  };
}
