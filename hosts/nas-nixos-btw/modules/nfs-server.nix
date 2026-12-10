{ ... }:

let
  nfsUid = 3000;
  nfsGid = 3000;
  squash = "all_squash,anonuid=${toString nfsUid},anongid=${toString nfsGid}";
  exportDirs = [
    "/mnt/DataDumpster/data-dumpster"
    "/mnt/DataDumpster/Live_Server_1"
    "/mnt/DataDumpster/Docker-Containers"
    "/mnt/DataDumpster/Docker-Containers-Backup"
    "/mnt/DataDumpster/Server-Backup"
    "/mnt/DataDumpster/Linux_Isos"
    "/mnt/DataDumpster/Photo-Backup"
    "/mnt/DataDumpster/cloud-data-dump"
    "/mnt/DataDumpster/shelvacu-data-dumpster-fire"
    "/mnt/DataDumpster/google-drive"
    "/mnt/DataDumpster/postgresql-docker"
  ];
in
{
  users.groups.nfsshare.gid = nfsGid;
  users.users.nfsshare = {
    isSystemUser = true;
    group = "nfsshare";
    uid = nfsUid;
  };

  systemd.tmpfiles.settings."00-nfs-share" = builtins.listToAttrs (
    map (dir: {
      name = dir;
      value.d = {
        user = "nfsshare";
        group = "nfsshare";
        mode = "0770";
      };
    }) exportDirs
  );

  services.nfs.server = {
    enable = true;
    # fixed ports for NFSv3 so the firewall can allow them
    lockdPort = 4001;
    mountdPort = 4002;
    statdPort = 4000;
    exports = ''
      /mnt/DataDumpster/data-dumpster 10.10.1.0/24(rw,sync,no_subtree_check,${squash})
      /mnt/DataDumpster/Live_Server_1 10.10.1.0/24(rw,sync,no_subtree_check,${squash})
      /mnt/DataDumpster/Docker-Containers 10.10.1.0/24(rw,sync,no_subtree_check,${squash})
      /mnt/DataDumpster/Docker-Containers-Backup 10.10.1.0/24(rw,sync,no_subtree_check,${squash})
      /mnt/DataDumpster/Server-Backup 10.10.1.0/24(rw,sync,no_subtree_check,${squash})
      /mnt/DataDumpster/Linux_Isos 10.10.1.0/24(rw,sync,no_subtree_check,${squash})
      /mnt/DataDumpster/Photo-Backup 10.10.1.0/24(rw,sync,no_subtree_check,${squash})
      /mnt/DataDumpster/cloud-data-dump 10.10.1.0/24(rw,sync,no_subtree_check,${squash})
      /mnt/DataDumpster/shelvacu-data-dumpster-fire 10.10.1.0/24(rw,sync,no_subtree_check,${squash})
      /mnt/DataDumpster/google-drive 10.10.1.0/24(rw,sync,no_subtree_check,${squash})
      /mnt/DataDumpster/postgresql-docker 10.10.1.0/24(rw,sync,no_subtree_check,${squash})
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
