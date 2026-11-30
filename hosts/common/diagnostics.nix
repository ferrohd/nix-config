{ pkgs, ... }:

{
  # ── I/O diagnostics ─────────────────────────────────────────────────────
  #
  # Both are root-only (iotop needs CAP_NET_ADMIN to read the taskstats
  # netlink interface), so they are system packages rather than home.packages.
  #
  # No Rust equivalents exist for either. `bottom` (in home.packages) reports
  # disk throughput but not per-device %util/await/aqu-sz, which is the reason
  # to reach for iostat in the first place.
  #
  # services.sysstat is deliberately left off: iostat/pidstat/mpstat all work
  # on demand, and enabling it only adds the sadc timer and /var/log/sa growth
  # needed for `sar` to replay history.
  environment.systemPackages = with pkgs; [
    sysstat # iostat, pidstat, mpstat, sar
    iotop-c # C rewrite of iotop: same flags, no Python closure
  ];
}
