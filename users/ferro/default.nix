{ pkgs, lib, config, inputs, isDesktop, ... }:

{
  imports = [
    # ── Shared modules ────────────────────────────────────────────────
    ../../modules/home/shell
    ../../modules/home/git.nix
    ../../modules/home/halloy.nix
    ../../modules/home/neovim.nix
    ../../modules/home/newsboat.nix
    ../../modules/home/spotify-player.nix
    ../../modules/home/terminal.nix
  ]
  ++ lib.optionals isDesktop [
    ../../modules/home/desktop
  ];

  # ── Home directory ──────────────────────────────────────────────────────
  home = {
    username = "ferro";
    homeDirectory = "/home/ferro";
    stateVersion = "25.11";
  };

  # ── Neovim ──────────────────────────────────────────────────────────────
  programs.neovim = {
    enable = true;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;
    withRuby = false;
    withPython3 = false;
  };

  # ── Yazi (TUI file manager) ─────────────────────────────────────────────
  programs.yazi = {
    enable = true;
    enableZshIntegration = true;
    shellWrapperName = "y";
  };

  # ── OpenCode (AI coding assistant) ──────────────────────────────────────
  #
  # OpenCode 2 split the config in two. opencode.json keeps server/project
  # settings; everything about the terminal client moved to a single global
  # cli.json, which replaces v1's tui.json. v2 reads tui.json exactly once, to
  # seed cli.json, and ignores it forever after — so `tui` is gone here and the
  # theme arrives through catppuccin's cli branch instead.
  #
  # The v1 keys were renamed: autoshare -> share, autoupdate -> update,
  # plugin -> plugins. The old names still parse but autoshare is flagged
  # deprecated in the v2 schema, so they are translated rather than left.
  programs.opencode = {
    enable = true;

    settings = {
      # Was autoshare = false, which only disabled *automatic* sharing and left
      # manual /share working. "manual" is that same behaviour; "disabled"
      # would be a tightening, not a translation.
      share = "manual";

      # Was autoupdate = true, which the v2 schema documents as identical to
      # "notify". Kept as notify rather than "disable" so a new release still
      # announces itself — the flake pin is what actually moves the version,
      # since the binary lives read-only in the store and cannot self-install.
      update = "notify";

      # @ex-machina's v1 plugin cannot load in OpenCode 2 (its 2.x line is an
      # unreleased 2.0.0-next prerelease). @cortexkit ships one package
      # supporting both generations; 2.18.0 is a stable release and its
      # peerDependency @opencode/plugin >=2.0.21 is satisfied by 2.4.4.
      # Pinned exactly: a bare name or moving tag lets the publisher run new
      # code at startup, and this plugin handles credentials.
      plugins = [ "@cortexkit/opencode-anthropic-auth" ];
    };

    # Terminal client settings -> cli.json, minus the theme, which catppuccin
    # supplies. OpenCode rewrites this file when a setting is changed in-app,
    # replacing the store symlink; port such changes here.
    cli = {
      animations = true;
      diffs.wrap = "word";
      session = {
        sidebar = "auto";
        scrollbar = false;
        thinking = "show";
        verbosity = "high";
        image_preview = true;
      };
      tabs.mode = "on";
      debug.devtools = true;
    };
  };

  # ── SSH config ──────────────────────────────────────────────────────────
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      "*" = {
        AddKeysToAgent = "yes";
      };
      "github.com" = {
        HostName = "github.com";
        User = "git";
        IdentityFile = "~/.ssh/id_ed25519";
      };
      "gitlab.com" = {
        HostName = "gitlab.com";
        User = "git";
        IdentityFile = "~/.ssh/id_ed25519";
      };
      "server" = {
        HostName = "server.tail0000.ts.net"; # Replace with your Tailscale hostname
        User = "ferro";
        IdentityFile = "~/.ssh/id_ed25519";
      };
    };
  };

  # ── SSH agent ───────────────────────────────────────────────────────────
  # The key is passphrase-protected and signs commits as well as authenticating
  # pushes, so without an agent both prompt every time. Exports SSH_AUTH_SOCK
  # from .zshenv; a forwarded agent is preserved.
  services.ssh-agent.enable = true;

  # ── Cargo build cache ───────────────────────────────────────────────────
  # build-dir (stable since Cargo 1.91) moves intermediate artifacts (deps,
  # incremental, build scripts) out of each workspace's target/, which keeps
  # only the final binaries. One place for the bulk means one place to prune:
  # per-project target/ dirs had grown to 173 GB here. The hash keys each
  # workspace by its manifest path, so projects never share a build dir.
  #
  # Dependencies get line tables instead of full debug info, usually the
  # largest single share of a dev build, and the bulk of link time.
  # Backtraces through them keep file:line; only stepping into dependency
  # code in a debugger loses variables. Workspace crates are untouched. Being
  # user config, this overrides any project's own dependency profile.
  home.file.".cargo/config.toml".text = ''
    [build]
    build-dir = "${config.xdg.cacheHome}/cargo/build/{workspace-path-hash}"

    [profile.dev.package."*"]
    debug = "line-tables-only"
  '';

  # Delete workspace build dirs with nothing written in 30 days. The next
  # build of that project is a full one, which a month-old cache mostly was
  # anyway after toolchain updates. {workspace-path-hash} is two levels deep.
  systemd.user.services.cargo-build-prune = {
    Unit.Description = "Prune cargo build dirs unused for 30 days";
    Service = {
      Type = "oneshot";
      ExecStart = lib.getExe (pkgs.writeShellApplication {
        name = "cargo-build-prune";
        runtimeInputs = [ pkgs.coreutils pkgs.findutils ];
        text = ''
          root="${config.xdg.cacheHome}/cargo/build"
          [ -d "$root" ] || exit 0
          for dir in "$root"/*/*/; do
            [ -d "$dir" ] || continue
            if [ -z "$(find "$dir" -mtime -30 -print -quit)" ]; then
              echo "pruning $dir"
              rm -rf -- "$dir"
            fi
          done
          find "$root" -mindepth 1 -maxdepth 1 -type d -empty -delete
        '';
      });
    };
  };
  systemd.user.timers.cargo-build-prune = {
    Unit.Description = "Prune cargo build dirs unused for 30 days";
    Timer = {
      OnCalendar = "weekly";
      Persistent = true;
    };
    Install.WantedBy = [ "timers.target" ];
  };


  # ── Packages ────────────────────────────────────────────────────────────
  home.packages = with pkgs; [
    # ── Dev tools ─────────────────────────────────────────────────────
    #
    # No cargo subcommands here — same reasoning as rust-analyzer in neovim.nix: they belong in
    # the project's dev shell, pinned alongside the toolchain that runs them.
    # cargo-{nextest,edit,flamegraph} are in templates/rust; cargo-watch is superseded by bacon,
    # cargo-audit by `cargo deny check advisories`.
    just
    tokei
    hyperfine
    python3
    uv

    # ── Kubernetes / DevOps ───────────────────────────────────────────
    kubectl
    kubernetes-helm
    kubectx
    kustomize
    fluxcd
    argocd
    terraform
    awscli2

    # ── Modern CLI ────────────────────────────────────────────────────
    curl
    wget
    ripgrep
    fd
    sd
    dust
    duf
    bottom
    fzf
    jq
    yq-go
    xh

    # ── System ────────────────────────────────────────────────────────
    fastfetch
    nix-tree
    nix-output-monitor
    nvd
    tealdeer
    ouch
    unzip # also the extraction backend file-roller shells out to
    p7zip
  ] ++ lib.optionals isDesktop [
    # ── Desktop apps ──────────────────────────────────────────────────
    brightnessctl
    # No programs.telegram-desktop module in home-manager and no
    # catppuccin.telegram module upstream — tdesktop stores its active theme
    # in tdata/ (opaque binary), so it cannot be set declaratively. Catppuccin
    # Mocha is applied once in-app via https://t.me/addtheme/ctp_mocha; it is a
    # cloud theme, so it lives on the account and survives rebuilds.
    telegram-desktop
    vlc
    zsync # delta-updates for AppImages (Eden ships .zsync files)
  ];

  # ── XDG directories ────────────────────────────────────────────────────
  xdg = {
    enable = true;
    userDirs = {
      enable = true;
      createDirectories = true;
      setSessionVariables = false;
    };
    mimeApps = lib.mkIf isDesktop {
      enable = true;
      defaultApplications = {
        "text/html" = "firefox.desktop";
        "x-scheme-handler/http" = "firefox.desktop";
        "x-scheme-handler/https" = "firefox.desktop";
        "application/pdf" = "firefox.desktop";
        "inode/directory" = "thunar.desktop";
      };
    };
  };

  # ── Firefox ─────────────────────────────────────────────────────────────
  programs.firefox = lib.mkIf isDesktop {
    enable = true;
    configPath = "${config.xdg.configHome}/mozilla/firefox";
    profiles.ferro = {
      isDefault = true;
      settings = {
        "browser.startup.homepage" = "about:blank";
        "browser.newtabpage.enabled" = false;
        "privacy.trackingprotection.enabled" = true;
        "privacy.trackingprotection.socialtracking.enabled" = true;
        "dom.security.https_only_mode" = true;
        "media.ffmpeg.vaapi.enabled" = true;
      };
      search = {
        default = "ddg";
        force = true;
      };
      extensions = {
        force = true;
        packages = with inputs.firefox-addons.packages.${pkgs.stdenv.hostPlatform.system}; [
          ublock-origin
          bitwarden
          sponsorblock
          return-youtube-dislikes
        ];
      };
    };
  };
  catppuccin.firefox = lib.mkIf isDesktop {
    profiles.ferro.enable = true;
  };

  # ── Vesktop ─────────────────────────────────────────────────────────────
  programs.vesktop = lib.mkIf isDesktop {
    enable = true;
    # FakeNitro — only want stream quality bypass (1080p60 / higher bitrate
    # screen share). enableStreamQualityBypass defaults to true but is set
    # explicitly here to document intent. The emoji/sticker bypasses also
    # default to true, so they must be disabled.
    vencord.settings.plugins.FakeNitro = {
      enabled = true;
      enableStreamQualityBypass = true;
      enableEmojiBypass = false;
      enableStickerBypass = false;
    };
  };

  # ── OBS Studio ──────────────────────────────────────────────────────────
  programs.obs-studio.enable = lib.mkIf isDesktop true;

  # ── Zed ────────────────────────────────────────────────────────────────
  programs.zed-editor.enable = lib.mkIf isDesktop true;

  # ── Zathura (PDF viewer) ───────────────────────────────────────────────
  programs.zathura.enable = lib.mkIf isDesktop true;

  # ── Imv (image viewer) ─────────────────────────────────────────────────
  programs.imv.enable = lib.mkIf isDesktop true;

  programs.home-manager.enable = true;
}
