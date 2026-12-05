# hosts/blackmesa/disk.nix — system drive layout (disko)
#
# The Corsair Force MP600 (PCIe 4.0, DRAM, TLC) on CPU lanes. Root used to be
# the Crucial P3, a DRAM-less QLC drive whose write latency collapsed under
# cargo builds and froze the desktop; the P3 is now the games drive.
#
# Addressed by id only: nvme0/nvme1 swap between boots, so a /dev/nvmeXn1 path
# here could point disko's wipe at the wrong drive.
#
# zstd:1 roughly halves cargo build output and the store on disk for little
# CPU. noatime keeps reads from turning into metadata writes.
let
  btrfsOpts = [ "compress=zstd:1" "noatime" ];
in
{
  disko.devices.disk.system = {
    type = "disk";
    device = "/dev/disk/by-id/nvme-Force_MP600_200682310001285416F3";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "fmask=0077" "dmask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "btrfs";
            extraArgs = [ "-f" "-L" "nixos" ];
            subvolumes = {
              "@root" = { mountpoint = "/"; mountOptions = btrfsOpts; };
              "@nix" = { mountpoint = "/nix"; mountOptions = btrfsOpts; };
              "@home" = { mountpoint = "/home"; mountOptions = btrfsOpts; };
            };
          };
        };
      };
    };
  };
}
