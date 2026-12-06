{ ... }:

{
  services.nfs.server.enable = true;
  # NFSv4-only (just TCP 2049, no rpcbind/mountd/statd needed)
  services.nfs.server.exports = ''
    /mnt/DataDumpster/data-dumpster 10.30.30.101(rw,sync,no_subtree_check)
    /mnt/DataDumpster/Live_Server_1 10.25.25.0/24(rw,sync,no_subtree_check) 10.30.30.0/24(rw,sync,no_subtree_check)
    /mnt/DataDumpster/Docker-Containers 10.25.25.0/24(rw,sync,no_subtree_check) 10.30.30.0/24(rw,sync,no_subtree_check)
    /mnt/DataDumpster/Docker-Containers-Backup 10.25.25.0/24(rw,sync,no_subtree_check) 10.30.30.0/24(rw,sync,no_subtree_check)
    /mnt/DataDumpster/Server-Backup 10.25.25.0/24(rw,sync,no_subtree_check) 10.30.30.0/24(rw,sync,no_subtree_check)
    /mnt/DataDumpster/Linux_Isos 10.25.25.0/24(rw,sync,no_subtree_check) 10.30.30.0/24(rw,sync,no_subtree_check)
    /mnt/DataDumpster/Photo-Backup 10.25.25.0/24(rw,sync,no_subtree_check) 10.30.30.0/24(rw,sync,no_subtree_check)
    /mnt/DataDumpster/cloud-data-dump 10.25.25.0/24(rw,sync,no_subtree_check) 10.30.30.0/24(rw,sync,no_subtree_check)
    /mnt/DataDumpster/shelvacu-data-dumpster-fire 10.25.25.0/24(rw,sync,no_subtree_check) 10.30.30.0/24(rw,sync,no_subtree_check)
    /mnt/DataDumpster/google-drive 10.25.25.0/24(rw,sync,no_subtree_check) 10.30.30.0/24(rw,sync,no_subtree_check)
    /mnt/DataDumpster/postgresql-docker 10.25.25.0/24(rw,sync,no_subtree_check) 10.30.30.0/24(rw,sync,no_subtree_check)
  '';

  networking.firewall.allowedTCPPorts = [ 2049 ];
}
