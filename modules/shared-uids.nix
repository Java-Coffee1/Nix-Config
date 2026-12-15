# Central registry of fixed UIDs/GIDs for service users that write to
# NFS-backed storage from more than one host. NFS matches ownership by raw
# numeric id, not by username, so a uid picked ad hoc on one host can quietly
# collide with an unrelated user/export elsewhere (see nas-nixos-btw's
# nfsshare at 3000). Add new services here first, then reference the value
# in both the host module (`users.users.<name>.uid`) and, if it needs real
# (non-squashed) ownership on the NAS, in nas-nixos-btw's nfs-server.nix
# export options - don't hardcode the number in either place.
{
  nfsshare = 3000; # nas-nixos-btw/modules/nfs-server.nix: all_squash anonuid/anongid
  crafty = 2010; # game-nixos-btw crafty-controller
}
