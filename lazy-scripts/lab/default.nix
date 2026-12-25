{ ... }:

{
  imports = [
    ./postgres-backup.nix
    ./outline-backup.nix
    ./outline-restore.nix
    ./jellyfin-backups.nix
    ./immich-backup.nix
    # ./gitea-backup.nix
    ./shel-backup-server.nix
    ./auth-invite.nix
  ];
}
