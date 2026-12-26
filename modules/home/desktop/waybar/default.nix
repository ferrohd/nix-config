{ pkgs, ... }:

{
  programs.waybar = {
    enable = true;
    package = pkgs.unstable.waybar;

    style = builtins.readFile ./style.css;

    settings = {
      mainBar = {
        layer = "top";
        position = "top";
        height = 34;
        margin-top = 6;
        margin-left = 12;
        margin-right = 12;
        spacing = 8;
        modules-left = [
          "custom/launcher"
          "hyprland/workspaces"
        ];
        modules-center = [
          "hyprland/window"
        ];
        modules-right = [
          "idle_inhibitor"
          "custom/cliphist"
          "mpris"
          "cpu"
          "memory"
          "network"
          "pulseaudio"
          "pulseaudio#mic"
          "clock"
          "tray"
        ];

        "custom/launcher" = {
          format = "  ";
          on-click = "rofi -show drun";
          tooltip = false;
        };

        "hyprland/workspaces" = {
          format = "{name}";
          format-icons = {
            "1" = "1";
            "2" = "2";
            "3" = "3";
            "4" = "4";
            "5" = "5";
            "6" = "6";
            "7" = "7";
            "8" = "8";
            "9" = "9";
            "10" = "10";
          };
          on-click = "activate";
          all-outputs = true;
        };

        "hyprland/window" = {
          format = "{}";
          separate-outputs = true;
        };

        cpu = {
          interval = 5;
          format = " {usage}%";
          tooltip = true;
        };

        memory = {
          interval = 10;
          format = " {}%";
          tooltip = true;
        };

        network = {
          interval = 2;
          format-ethernet = "󰈀  {bandwidthUpBytes}  {bandwidthDownBytes}";
          format-wifi = "  {bandwidthUpBytes}  {bandwidthDownBytes}";
          format-disconnected = "󰌙 disconnected";
          tooltip-format-ethernet = "{ifname}  {ipaddr}/{cidr}\n  {gwaddr}\n  {bandwidthUpBytes}   {bandwidthDownBytes}";
          tooltip-format-wifi = "{essid} ({signalStrength}%)  {ipaddr}/{cidr}\n  {gwaddr}\n  {bandwidthUpBytes}   {bandwidthDownBytes}";
          tooltip-format-disconnected = "Disconnected";
        };

        pulseaudio = {
          format = "{icon} {volume}%";
          format-bluetooth = "{icon} {volume}% ";
          format-bluetooth-muted = " {icon} ";
          format-muted = " {volume}%";
          format-icons = {
            headphones = "";
            hands-free = "";
            headset = "";
            phone = "";
            portable = "";
            car = "";
            default = [ "" "" "" ];
          };
          scroll-step = 5;
          on-click = "pavucontrol";
        };

        # Waybar picks the format from the speaker state, so every variant shows the mic
        "pulseaudio#mic" = {
          format = "{format_source}";
          format-muted = "{format_source}";
          format-bluetooth = "{format_source}";
          format-bluetooth-muted = "{format_source}";
          format-source = "󰍬 {volume}%";
          format-source-muted = "󰍭 muted";
          tooltip-format = "{source_desc}";
          target = "source";
          scroll-step = 5;
          on-click = "swayosd-client --input-volume mute-toggle";
          on-click-right = "pavucontrol --tab=4";
        };

        clock = {
          format = " {:%H:%M}";
          format-alt = " {:%d/%m/%Y}";
          tooltip-format = "{:%A, %d %B %Y}";
          interval = 30;
        };

        tray = {
          spacing = 8;
        };

        idle_inhibitor = {
          format = "{icon}";
          format-icons = {
            activated = "󰅶"; # caffeine on — hypridle suppressed
            deactivated = "󰛊";
          };
          tooltip = true;
        };

        "custom/cliphist" = {
          format = "󰅍";
          on-click = "cliphist list | rofi -dmenu | cliphist decode | wl-copy";
          tooltip = false;
        };

        mpris = {
          format = "{player_icon} {title}";
          format-paused = " {title}";
          player-icons = {
            default = "";
            mpv = "";
          };
          status-icons = {
            paused = "";
          };
          max-length = 35;
          tooltip-format = "{title} — {artist}\n{player}";
        };
      };
    };
  };

}
