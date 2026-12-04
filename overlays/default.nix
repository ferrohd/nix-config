# ── Package overlays: patch, pin, or add packages to nixpkgs ─────────────
{ opencode, nixpkgs-unstable, ... }:

[
  # ── Unstable packages ─────────────────────────────────────────────────────
  # Provides pkgs.unstable.* for packages that need bleeding-edge versions.
  # Used for: Hyprland desktop stack, Ghostty, kernel + Nvidia drivers, etc.
  (final: _prev: {
    unstable = import nixpkgs-unstable {
      inherit (final.stdenv.hostPlatform) system;
      config.allowUnfree = true;
    };
  })

  # ── OpenCode (from its own flake) ────────────────────────────────────────
  #
  # Taken from the flake's own packages rather than rebuilt with callPackage:
  # opencode pins its own nixpkgs, and its node_modules hash is only valid for
  # the bun that nixpkgs ships. Building it against ours would invalidate it.
  #
  # The v2.4.4 tag ships a stale vendor hash in nix/hashes.json — upstream
  # updates it by hand (that is what their node_modules_updater package is for,
  # it builds with lib.fakeHash so the failure prints the real one) and missed
  # it for this release. The pinned value is left over from an earlier lockfile,
  # so `bun install --frozen-lockfile` produces different content and the
  # fixed-output derivation refuses to finish.
  #
  # Corrected here rather than worked around. The output is genuinely
  # reproducible — three independent builds of node_modules_updater on this
  # rev all produced the hash below — so this is still a real content pin, not
  # a hash that happens to match today's registry. It must be rechecked on
  # every opencode bump, exactly like upstream's own.
  (final: _prev:
    let
      ocPkgs = opencode.packages.${final.stdenv.hostPlatform.system};
    in
    {
      opencode = ocPkgs.opencode.override {
        node_modules = ocPkgs.opencode.node_modules.overrideAttrs (_: {
          outputHash = "sha256-9UT1bxXzWyavSQuQed8P7jBGd21qIPQYIA7fnn2K2jI=";
        });
      };
    })

  # ── Custom packages from pkgs/ ───────────────────────────────────────────
  (final: _prev: {
    apple-color-emoji = final.callPackage ../pkgs/apple-color-emoji { };
  })
]
