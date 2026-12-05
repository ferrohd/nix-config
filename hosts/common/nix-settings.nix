{ pkgs, inputs, ... }:

{
  # ── Nix daemon settings ─────────────────────────────────────────────────
  nix = {
    package = pkgs.nixVersions.latest;

    # Pin the registry so `nix run nixpkgs#foo` uses this exact nixpkgs
    registry = {
      nixpkgs.flake = inputs.nixpkgs;
      nixpkgs-unstable.flake = inputs.nixpkgs-unstable;
    };

    # Keep flake inputs in the store for offline eval
    channel.enable = false;
    nixPath = [ "nixpkgs=flake:nixpkgs" ];

    # SCHED_BATCH: builds still get every idle cycle, but the scheduler stops
    # treating them as interactive, so the desktop wins when both want a core.
    daemonCPUSchedPolicy = "batch";

    settings = {
      # Enable flakes & the new nix command
      experimental-features = [
        "nix-command"
        "flakes"
      ];

      # Build optimisation
      auto-optimise-store = true;
      max-jobs = "auto";
      cores = 0; # use all cores per build
      sandbox = true;

      # Trusted users (can push to binary caches, etc.)
      trusted-users = [ "@wheel" ];
      allowed-users = [ "@wheel" ];

      extra-substituters = [
        "https://nix-community.cachix.org"
        "https://hyprland.cachix.org"
        "https://catppuccin.cachix.org"
      ];
      extra-trusted-public-keys = [
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
        "catppuccin.cachix.org-1:noG/4HkbhJb+lUAdKrph6LaozJvAeEEZj4N732IysmU="
      ];

      accept-flake-config = true;
      warn-dirty = false;
    };

    # Garbage collection — weekly, keep last 7 days
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 7d";
    };

  };
}
