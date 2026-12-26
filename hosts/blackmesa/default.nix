# hosts/blackmesa — AMD/Nvidia workstation, dual 4K, gaming
{ config, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./disk.nix
  ];

  networking.hostName = "blackmesa";

  # ── Nvidia GPU ──────────────────────────────────────────────────────────
  hardware.graphics = {
    enable = true;
    enable32Bit = true; # native games are often ELF32 (L4D2's hl2_linux is)
  };
  hardware.nvidia = {
    open = true;
    modesetting.enable = true;
    powerManagement.enable = false;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
    prime = {
      offload = {
        enable = true;
        enableOffloadCmd = true; # ships `nvidia-offload <cmd>` for non-Steam programs
      };
      amdgpuBusId = "PCI:122@0:0:0"; # AMD Radeon Graphics (iGPU), PCI 0000:7a:00.0 — drives both monitors
      nvidiaBusId = "PCI:1@0:0:0"; # RTX 3090 Ti (dGPU), PCI 0000:01:00.0 — compute/offload only
    };
  };
  services.xserver.videoDrivers = [ "nvidia" ];

  # Load amdgpu in stage 1. thunderbolt already loads there (initrd
  # availableKernelModules) and tears down a dock DP tunnel if the iGPU
  # doesn't finish DPRX negotiation within 12s (thunderbolt.dprx_timeout).
  # Loaded by udev after switch-root, amdgpu can miss that window on a slow
  # boot (btrfs log replay), and the second monitor never comes up.
  hardware.amdgpu.initrd.enable = true;

  # Displays attach to the AMD iGPU through the dock, so GLX apps default to
  # it. Offload all Steam games to the 3090 Ti.
  myconfig.gaming.nvidiaOffload.enable = true;

  # ── Game streaming ──────────────────────────────────────────────────────
  # Capture/encode land on the AMD iGPU, since the dock drives both displays
  # from it. Encoder selection is left to Sunshine's autodetection.
  myconfig.sunshine.enable = true;

  # ── Reverse engineering ─────────────────────────────────────────────────
  # Full kit; see modules/nixos/reverse-engineering.nix for the sub-group
  # toggles if the closure needs trimming.
  myconfig.reverseEngineering.enable = true;

  # ── Firewall ────────────────────────────────────────────────────────────
  # Steam ports come from programs.steam.*.openFirewall in modules/nixos/gaming.nix.
  networking.firewall.allowedUDPPorts = [
    24872 # Eden emulator LDN room (when hosting)
    7777 # Absolum online co-op — direct/LAN peers
  ];

  # ── DNS blackhole ───────────────────────────────────────────────────────
  # BattlEye backend shards. 0.0.0.0 makes connect() fail immediately rather
  # than hanging until the DNS/TCP timeout.
  #
  # Reaches both lookup paths: NSS consults `files` before resolved's stub
  # (127.0.0.53), and resolved itself reads /etc/hosts (ReadEtcHosts=yes).
  networking.hosts."0.0.0.0" = [
    "paradise-s1.battleye.com"
    "test-s1.battleye.com"
    "paradiseenhanced-s1.battleye.com"
  ];

  # ── Thunderbolt ─────────────────────────────────────────────────────────
  services.hardware.bolt.enable = true;

  # ── Storage I/O ─────────────────────────────────────────────────────────
  # Root is on the MP600 (disk.nix), but the Crucial P3 (DRAM-less QLC, now
  # cargo's build scratch) and the SATA disks are still slow under sustained
  # writes: the P3's write latency climbed into seconds when it held root.
  # With the default 20%-of-RAM dirty limit (~10 GiB here) a bulk writer to
  # any of them floods the page cache, and every fsync on the desktop queues
  # behind the flush. Small absolute limits make the writer throttle itself
  # instead of the whole system stalling.
  boot.kernel.sysctl = {
    "vm.dirty_background_bytes" = 134217728; # 128 MiB
    "vm.dirty_bytes" = 536870912; # 512 MiB
  };

  # BFQ on the slow devices so interactive I/O isn't starved by bulk writers.
  # Matched by model rather than name: nvme0/nvme1 swap between boots. The
  # MP600 keeps the default (none).
  boot.kernelModules = [ "bfq" ];
  services.udev.extraRules = ''
    ACTION=="add|change", KERNEL=="nvme[0-9]*n[0-9]*", ENV{DEVTYPE}=="disk", ATTRS{model}=="CT1000P3PSSD8*", ATTR{queue/scheduler}="bfq"
    ACTION=="add|change", KERNEL=="sd[a-z]*", ENV{DEVTYPE}=="disk", ATTRS{model}=="CT2000BX500SSD1*", ATTR{queue/scheduler}="bfq"
    ACTION=="add|change", KERNEL=="sd[a-z]*", ENV{DEVTYPE}=="disk", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq"
  '';

  # No swap partition: zram keeps a compressed swap in RAM, so under memory
  # pressure anonymous pages go there instead of program code being evicted
  # and re-read from disk.
  zramSwap.enable = true;

  # Scrub verifies btrfs checksums against the data; defaults to every btrfs
  # filesystem in fileSystems, deduplicated by device.
  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
  };

  # ── Secondary disks ─────────────────────────────────────────────────────
  # The Crucial P3 is scratch space for cargo's intermediate build output
  # (build.build-dir, see users/ferro/default.nix): the bulk of every Rust
  # project's disk use, and all of it disposable. It is mounted over the
  # build-dir path rather than build-dir pointing at it, so the cargo config
  # stays the same on every host. zstd:1 means fewer bytes through its small
  # SLC cache. X-mount.owner hands the subvolume root to ferro on every mount;
  # tmpfiles can't, as it refuses a root-owned path below a user-owned one.
  #
  # The mount is required, not nofail: when it timed out at boot, builds fell
  # back to the MP600, and the P3 mounted later on top of them, hiding them
  # from du and from cargo-build-prune. A missing P3 now stops boot in
  # emergency mode instead. The P3 shows up ~25s after switch-root, which the
  # 10s device timeout used to miss, so it gets the full 90s.
  #
  # The former Windows data disks stay NTFS with their contents in place.
  # ntfs3 is the in-kernel driver. Automount means a missing or dirty disk
  # never holds up boot; if one comes up read-only after an unclean shutdown,
  # `sudo ntfsfix -d /dev/sdX` clears the dirty flag. The old Windows install
  # on the WD Black 500 GB is deliberately not mounted.
  fileSystems =
    let
      ntfs = uuid: {
        device = "/dev/disk/by-uuid/${uuid}";
        fsType = "ntfs3";
        noCheck = true; # no NTFS fsck on Linux; ntfsfix is manual
        options = [
          "uid=1000" # ferro
          "gid=100" # users
          "noatime"
          "nofail"
          "x-systemd.automount"
          "x-systemd.device-timeout=10s"
        ];
      };
    in
    {
      "/home/ferro/.cache/cargo/build" = {
        device = "/dev/disk/by-label/scratch";
        fsType = "btrfs";
        options = [
          "subvol=@build"
          "compress=zstd:1"
          "noatime"
          "x-systemd.device-timeout=90s"
          "X-mount.owner=1000" # ferro
          "X-mount.group=100" # users
        ];
      };
      "/mnt/dati" = ntfs "04783DDF783DCFE2"; # WD Blue 1 TB
      "/mnt/dati2" = ntfs "7E06D9C206D97C19"; # Seagate Barracuda 1 TB
      "/mnt/storage" = ntfs "DCF0172BF0170B80"; # Crucial BX500 2 TB
    };

  # ── Host-specific packages ─────────────────────────────────────────────
  environment.systemPackages = with pkgs; [
    nvtopPackages.nvidia
    lm_sensors
    pciutils
    usbutils
    mesa-demos
    vulkan-tools
    # Hardware/firmware info
    lshw
    inxi
    hwinfo
    dmidecode
    # Disk health and filesystems
    smartmontools
    nvme-cli
    compsize # real on-disk size of compressed btrfs data
    ntfs3g # ntfsfix, for the NTFS data disks
    efibootmgr
    # Network monitoring/diagnostics
    nethogs
    iftop
    bandwhich
    iperf3
    # System diagnostics — sysstat/iotop-c come from hosts/common/diagnostics.nix
    powertop
    ncdu
    tree
  ];

  system.stateVersion = "25.11";
}
