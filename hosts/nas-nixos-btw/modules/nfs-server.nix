{ ... }:

{
  services.nfs.server = {
    enable = true;
    # fixed ports for NFSv3 so the firewall can allow them
    lockdPort = 4001;
    mountdPort = 4002;
    statdPort = 4000;
    exports = ''
      /mnt/DataDumpster/data-dumpster 10.10.1.0/24(rw,sync,no_subtree_check)
      /mnt/DataDumpster/Live_Server_1 10.10.1.0/24(rw,sync,no_subtree_check)
      /mnt/DataDumpster/Docker-Containers 10.10.1.0/24(rw,sync,no_subtree_check)
      /mnt/DataDumpster/Docker-Containers-Backup 10.10.1.0/24(rw,sync,no_subtree_check)
      /mnt/DataDumpster/Server-Backup 10.10.1.0/24(rw,sync,no_subtree_check)
      /mnt/DataDumpster/Linux_Isos 10.10.1.0/24(rw,sync,no_subtree_check)
      /mnt/DataDumpster/Photo-Backup 10.10.1.0/24(rw,sync,no_subtree_check)
      /mnt/DataDumpster/cloud-data-dump 10.10.1.0/24(rw,sync,no_subtree_check)
      /mnt/DataDumpster/shelvacu-data-dumpster-fire 10.10.1.0/24(rw,sync,no_subtree_check)
      /mnt/DataDumpster/google-drive 10.10.1.0/24(rw,sync,no_subtree_check)
      /mnt/DataDumpster/postgresql-docker 10.10.1.0/24(rw,sync,no_subtree_check)
    '';
  };

  networking.firewall = {
    enable = true;
    # for NFSv3; view with `rpcinfo -p`
    allowedTCPPorts = [
      111
      2049
      4000
      4001
      4002
      20048
    ];
    allowedUDPPorts = [
      111
      2049
      4000
      4001
      4002
      20048
    ];
  };
}
