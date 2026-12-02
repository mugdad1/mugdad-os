# Shared waybar bar definition. `wsModule` is the workspace module of the
# compositor being configured (only hyprland/workspaces now).
variables: wsModule: let
  custom = import ./theme.nix;
  btop = "${variables.terminal} -e btop";
in
  with custom; {
    position = "bottom";
    layer = "top";
    height = 28;
    margin-top = 0;
    margin-bottom = 0;
    margin-left = 0;
    margin-right = 0;
    modules-left = [
      "custom/launcher"
      wsModule
      "tray"
    ];
    modules-center = ["clock"];
    modules-right = [
      "cpu"
      "memory"
      "pulseaudio"
      "battery"
      "custom/notification"
      "custom/nightlight"
      "custom/inhibit"
      "custom/power-menu"
    ];
    # Both modules expose the same {name} token; disable-scroll is supported
    # by both too.
    ${wsModule} = {
      disable-scroll = true;
      format = "{name}";
    };
    clock = {
      calendar = {
        format = {
          today = "<span color='#98971A'><b>{}</b></span>";
        };
      };
      format = "{:%H:%M}";
      tooltip = "true";
      tooltip-format = "<big>{:%Y %B}</big>\n<tt><small>{calendar}</small></tt>";
      format-alt = "{:%d/%m}";
    };
    cpu = {
      format = "<span foreground='${green}'> </span> {usage}%";
      format-alt = "<span foreground='${green}'> </span> {avg_frequency} GHz";
      interval = 2;
      on-click-right = btop;
    };
    memory = {
      format = "<span foreground='${cyan}'>󰟜 </span>{}%";
      format-alt = "<span foreground='${cyan}'>󰟜 </span>{used} GiB";
      interval = 2;
      on-click-right = btop;
    };
    tray = {
      icon-size = 20;
      spacing = 8;
    };
    pulseaudio = {
      format = "{icon} {volume}%";
      format-muted = "<span foreground='${blue}'> </span> {volume}%";
      format-icons = {
        default = ["<span foreground='${blue}'> </span>"];
      };
      scroll-step = 2;
      on-click = "pamixer -t";
      on-click-right = "pavucontrol";
    };
    battery = {
      format = "<span foreground='${yellow}'>{icon}</span> {capacity}%";
      format-icons = [
        " "
        " "
        " "
        " "
        " "
      ];
      format-charging = "<span foreground='${yellow}'> </span>{capacity}%";
      format-full = "<span foreground='${yellow}'> </span>{capacity}%";
      format-warning = "<span foreground='${yellow}'> </span>{capacity}%";
      interval = 5;
      states = {
        warning = 20;
      };
      format-time = "{H}h{M}m";
      tooltip = true;
      tooltip-format = "{time}";
    };
    "custom/launcher" = {
      format = "";
      on-click = "random-wallpaper";
      on-click-right = "${variables.launcher} -show drun";
      tooltip = "true";
      tooltip-format = "Random Wallpaper";
    };
    "custom/notification" = {
      tooltip = true;
      tooltip-format = "Notifications";
      format = "{icon}";
      format-icons = {
        notification = "<span foreground='${red}'><sup></sup></span>";
        none = "";
        dnd-notification = "<span foreground='${red}'><sup></sup></span>";
        dnd-none = "";
        inhibited-notification = "<span foreground='${red}'><sup></sup></span>";
        inhibited-none = "";
        dnd-inhibited-notification = "<span foreground='${red}'><sup></sup></span>";
        dnd-inhibited-none = "";
      };
      return-type = "json";
      exec-if = "which swaync-client";
      exec = "swaync-client -swb";
      on-click = "swaync-client -t -sw";
      on-click-right = "swaync-client -d -sw";
      escape = true;
    };
    "custom/inhibit" = {
      tooltip = true;
      tooltip-format = "{alt} (click to toggle)";
      return-type = "json";
      exec = "toggle-inhibit status";
      on-click = "toggle-inhibit toggle";
      interval = 2;
      escape = true;
    };
    "custom/nightlight" = {
      tooltip = true;
      tooltip-format = "{alt}";
      return-type = "json";
      exec = "toggle-nightlight status";
      on-click = "toggle-nightlight toggle";
      interval = 2;
      escape = true;
    };
    "custom/power-menu" = {
      tooltip = true;
      tooltip-format = "Power menu";
      format = "<span foreground='${red}'> </span>";
      on-click = "power-menu";
    };
  }
