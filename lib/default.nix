{ inputs }:

let
  inherit (inputs.nixpkgs) lib;
in
{
  # ── mkHost ──────────────────────────────────────────────────────────────
  # Build a full NixOS + Home-Manager configuration for a host.
  #
  # Args:
  #   hostname     : string     — maps to hosts/<hostname>/
  #   system       : string     — e.g. "x86_64-linux"
  #   users        : [ string ] — list of usernames (from users/<name>/)
  #   desktop      : bool       — enables GUI modules when true
  #   secureBoot   : bool       — enables lanzaboote Secure Boot
  #   extraModules : [ module ] — hardware-specific or one-off modules
  #
  mkHost =
    { hostname
    , system ? "x86_64-linux"
    , users ? [ ]
    , desktop ? true
    , secureBoot ? false
    , extraModules ? [ ]
    ,
    }:
    let
      # Shared specialArgs available in every NixOS + HM module
      specialArgs = {
        inherit inputs hostname;
        flake = inputs.self;
        isDesktop = desktop;
      };

      # Single source of truth for theming — change flavor/accent here.
      # autoEnable is set explicitly because catppuccin/nix is moving to it for
      # port enrolment, leaving `enable` as a global kill switch. Stating both
      # pins today's behaviour (auto-enrol every supported port) across that
      # change instead of inheriting whatever the new default becomes.
      catppuccinDefaults = {
        catppuccin = { enable = true; autoEnable = true; flavor = "mocha"; accent = "mauve"; };
      };
    in
    lib.nixosSystem {
      inherit system specialArgs;
      modules = [
        # ── Host-specific config ──────────────────────────────────────
        ../hosts/${hostname}

        # ── Shared system modules (locale, networking, security…) ─────
        ../hosts/common

        # ── Containers ────────────────────────────────────────────────
        ../modules/nixos/docker.nix

        # ── Reverse engineering ───────────────────────────────────────
        # Imported everywhere, but stays off until a host opts in with
        # myconfig.reverseEngineering.enable. Not in the desktop branch
        # so a headless host can still enable the CLI sub-groups.
        ../modules/nixos/reverse-engineering.nix

        # ── Secrets ───────────────────────────────────────────────────
        inputs.sops-nix.nixosModules.sops

        # ── Theming ───────────────────────────────────────────────────
        inputs.catppuccin.nixosModules.catppuccin
        catppuccinDefaults
      ]
      # ── Secure Boot (opt-in per host) ─────────────────────────────────
      ++ lib.optionals secureBoot [
        inputs.lanzaboote.nixosModules.lanzaboote
        ../modules/nixos/secure-boot.nix
      ]
      # ── Desktop / GUI modules ─────────────────────────────────────────
      ++ lib.optionals desktop [
        ../modules/nixos/hyprland.nix
        ../modules/nixos/audio.nix
        ../modules/nixos/bluetooth.nix
        ../modules/nixos/filemanager.nix
        ../modules/nixos/gaming.nix
        # Imported everywhere, but stays off until a host opts in with
        # myconfig.sunshine.enable (unlike hyprland below).
        ../modules/nixos/sunshine.nix
        { myconfig.hyprland.enable = true; boot.plymouth.enable = true; }
      ]
      # ── Home-Manager integration ──────────────────────────────────────
      ++ [
        inputs.home-manager.nixosModules.home-manager
        {
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            backupFileExtension = "hm-backup";
            extraSpecialArgs = specialArgs;
            sharedModules = [
              inputs.catppuccin.homeModules.catppuccin
              catppuccinDefaults
            ];
            users = lib.genAttrs users (user: import ../users/${user});
          };
        }
      ]
      # ── User system-level accounts ────────────────────────────────────
      ++ map (user: ../users/${user}/system.nix) users
      # ── Extra per-host modules (hardware, etc.) ───────────────────────
      ++ extraModules;
    };
}
