{ pkgs, ... }:

{
  # ── Git ──────────────────────────────────────────────────────────────────
  programs.git = {
    enable = true;
    # send-email's SMTP login works in plain git already; gitFull adds
    # git-credential-libsecret, for the app password in gnome-keyring.
    package = pkgs.gitFull;

    signing = {
      key = "~/.ssh/id_ed25519.pub";
      signByDefault = true;
    };

    settings = {
      user = {
        name = "Alessandro Ferrara";
        email = "aleferrara1998@gmail.com";
      };
      alias = {
        co = "checkout";
        br = "branch";
        ci = "commit";
        st = "status -sb";
        lg = "log --oneline --graph --decorate --all -20";
        wip = "!git add -A && git commit -m 'WIP: checkpoint'";
        undo = "reset --soft HEAD~1";
        amend = "commit --amend --no-edit";
      };
      init.defaultBranch = "main";
      pull.rebase = true;
      push.autoSetupRemote = true;
      fetch.prune = true;
      merge.conflictstyle = "zdiff3";
      diff.algorithm = "histogram";
      rerere.enabled = true; # remember conflict resolutions
      column.ui = "auto";
      branch.sort = "-committerdate";
      gpg.format = "ssh";
      core = {
        autocrlf = "input";
      };
      sendemail = {
        smtpServer = "smtp.gmail.com";
        smtpServerPort = 587;
        smtpEncryption = "tls";
        smtpUser = "aleferrara1998@gmail.com";
      };
      # The Gmail app password: asked once, then kept in gnome-keyring.
      credential."smtp://smtp.gmail.com:587".helper = "libsecret";
    };

    ignores = [
      # OS
      ".DS_Store"

      # Editors
      ".idea/"
      ".vscode/"
      "*.swp"
      "*~"

      # Nix
      "result"
      "result-*"

      # Environment
      ".direnv/"
      ".envrc.local"
    ];
  };

  # b4: the kernel's tool for patch series, v2s and replying to review.
  home.packages = [ pkgs.b4 ];

  # ── Delta (beautiful diffs) ──────────────────────────────────────────────
  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options = {
      navigate = true;
      line-numbers = true;
      side-by-side = false;
      dark = true;
    };
  };

  # ── GitHub CLI ──────────────────────────────────────────────────────────
  programs.gh = {
    enable = true;
    settings = {
      git_protocol = "ssh";
      prompt = "enabled";
    };
  };

  # ── Lazygit (TUI git client) ────────────────────────────────────────────
  programs.lazygit = {
    enable = true;
    settings = {
      gui = {
        showIcons = true;
        nerdFontsVersion = "3";
        theme.lightTheme = false;
      };
      git.paging = {
        colorArg = "always";
        pager = "delta --paging=never";
      };
    };
  };

  # ── Jujutsu (jj) ────────────────────────────────────────────────────────
  programs.jujutsu = {
    enable = true;
    settings = {
      user = {
        name = "Alessandro Ferrara";
        email = "aleferrara1998@gmail.com";
      };

      ui = {
        default-command = "log";
        pager = "delta";
        diff-formatter = [ "delta" "--color-only" "$left" "$right" ];
      };

      signing = {
        behavior = "own";
        backend = "ssh";
        key = "~/.ssh/id_ed25519.pub";
      };

      remotes = {
        origin = {
          auto-track-bookmarks = "*";
        };
      };

      templates = {
        # Bookmark name auto-generated when pushing a change to a Git remote.
        # Replaces the deprecated git.push-bookmark-prefix (jj 0.35+).
        git_push_bookmark = ''"ferro/push-" ++ change_id.short()'';
      };

      aliases = {
        l = [ "log" ];
        s = [ "status" ];
        d = [ "diff" ];
        n = [ "new" ];
        e = [ "edit" ];
        tug = [ "bookmark" "move" "--from" "closest_bookmark(@-)" "--to" "@-" ];
      };
    };
  };
}
