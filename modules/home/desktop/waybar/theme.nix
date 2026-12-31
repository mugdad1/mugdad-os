# Waybar theme presets adapted from zaneyos to the local Gruvbox palette.
# Selected per host with `variables.waybarTheme` (gruvbox | ddubs | simple).
variables: let
  g = import ../../../../lib/gruvbox.nix;
  c = g.css;

  base = {
    inherit c;
    inherit (c) red green blue;
    font = "Iosevka Nerd Font";
    font_size = "18px";
    font_weight = "bold";
    text_color = c.fg0;
    background_1 = c.bg0;
    border_color = c.light_gray;
    yellow = c.bright_yellow;
    cyan = c.aqua;
    orange_bright = c.bright_orange;
    opacity = "1";
  };

  themes = {
    # Original flat gruvbox bar (bottom, matches the sway look).
    gruvbox =
      base
      // {
        style = ''
          * {
            border: none;
            border-radius: 0px;
            padding: 0;
            margin: 0;
            font-family: ${base.font};
            font-weight: ${base.font_weight};
            opacity: ${base.opacity};
            font-size: ${base.font_size};
          }

          window#waybar {
            background: ${c.bg0};
            border-top: 1px solid ${c.light_gray};
          }

          tooltip {
            background: ${c.bg0};
            border: 1px solid ${c.light_gray};
          }
          tooltip label {
            margin: 5px;
            color: ${c.fg0};
          }

          #workspaces {
            padding-left: 15px;
          }
          #workspaces button {
            color: ${c.bright_yellow};
            padding-left: 5px;
            padding-right: 5px;
            margin-right: 10px;
          }
          #workspaces button.empty {
            color: ${c.fg0};
          }
          #workspaces button.active {
            color: ${c.bright_orange};
          }

          #clock {
            color: ${c.fg0};
          }

          #tray {
            margin-left: 10px;
            color: ${c.fg0};
          }
          #tray menu {
            background: ${c.bg0};
            border: 1px solid ${c.light_gray};
            padding: 8px;
          }
          #tray menuitem {
            padding: 1px;
          }

          #pulseaudio, #cpu, #memory, #battery, #custom-notification, #custom-nightlight,
          #custom-hyprbindings, #custom-power-menu {
            padding-left: 5px;
            padding-right: 5px;
            margin-right: 10px;
            color: ${c.fg0};
          }

          #pulseaudio, #custom-notification, #custom-nightlight {
            margin-left: 15px;
          }

          #custom-power-menu {
            padding-right: 2px;
            margin-right: 5px;
          }

          #custom-nightlight.active {
            color: ${c.bright_yellow};
          }
          #custom-nightlight.warmer {
            color: ${c.red};
          }

          #custom-launcher {
            font-size: 20px;
            color: ${c.fg0};
            font-weight: bold;
            margin-left: 15px;
            padding-right: 10px;
          }
        '';
      };

    # Rounded floating cards, gradient workspaces/clock (zaneyos "ddubs" style).
    ddubs =
      base
      // {
        style = ''
          * {
            border: none;
            border-radius: 0px;
            min-height: 0;
            font-family: ${base.font};
            font-weight: ${base.font_weight};
            font-size: ${base.font_size};
          }

          window#waybar {
            background: rgba(0, 0, 0, 0);
            color: ${c.fg0};
          }

          tooltip {
            background: ${c.bg0_h};
            border: 1px solid ${c.bright_yellow};
            border-radius: 12px;
          }
          tooltip label {
            color: ${c.bright_yellow};
          }

          #workspaces {
            color: ${c.bg0};
            background: ${c.bg1};
            margin: 4px 4px;
            padding: 5px 5px;
            border-radius: 16px;
          }
          #workspaces button {
            font-weight: bold;
            padding: 0px 6px;
            margin: 0px 3px;
            border-radius: 16px;
            color: ${c.bg0};
            background: linear-gradient(45deg, ${c.orange}, ${c.bright_yellow});
            opacity: 0.5;
            transition: all 0.3s cubic-bezier(0.55, -0.68, 0.48, 1.682);
          }
          #workspaces button.empty {
            color: ${c.bg0};
            opacity: 0.35;
          }
          #workspaces button.active {
            opacity: 1.0;
            min-width: 40px;
          }
          #workspaces button:hover {
            opacity: 0.8;
          }

          #custom-launcher {
            font-size: 20px;
            font-weight: bold;
            color: ${c.bright_yellow};
            background: ${c.bg1};
            margin: 4px 0px 4px 7px;
            padding: 0px 14px;
            border-radius: 8px;
          }

          #tray {
            font-size: 18px;
            background: ${c.bg0_h};
            color: ${c.fg0};
            margin: 4px 0px 4px 7px;
            padding: 0px 14px;
            border-radius: 8px;
          }
          #tray menu {
            background: ${c.bg0};
            border: 1px solid ${c.bright_yellow};
            padding: 8px;
          }
          #tray menuitem {
            padding: 1px;
          }

          #cpu, #memory, #pulseaudio, #battery, #custom-notification,
          #custom-nightlight, #custom-hyprbindings, #custom-power-menu {
            font-weight: bold;
            background: ${c.bg0_h};
            color: ${c.fg0};
            margin: 4px 0px;
            margin-left: 7px;
            padding: 0px 14px;
            border-radius: 8px;
          }

          #custom-hyprbindings {
            color: ${c.bright_blue};
          }

          #custom-nightlight.active {
            color: ${c.bright_yellow};
          }
          #custom-nightlight.warmer {
            color: ${c.bright_red};
          }
          #custom-power-menu {
            color: ${c.bright_red};
            margin-right: 7px;
          }

          #clock {
            font-weight: bold;
            background: linear-gradient(90deg, ${c.aqua}, ${c.blue});
            color: ${c.bg0_h};
            margin: 4px 0px;
            padding: 0px 14px;
            border-radius: 16px;
          }
        '';
      };

    # Compact solid segments with square corners (zaneyos "simple" style).
    simple =
      base
      // {
        style = ''
          * {
            border: none;
            border-radius: 0px;
            min-height: 0;
            font-family: ${base.font};
            font-weight: ${base.font_weight};
            font-size: 14px;
          }

          window#waybar {
            background: ${c.bg0};
            color: ${c.fg};
          }

          tooltip {
            background: ${c.bg0};
            border: 1px solid ${c.fg4};
            border-radius: 12px;
          }
          tooltip label {
            color: ${c.fg0};
          }

          #workspaces {
            background: ${c.bg1};
            padding: 0px 5px;
          }
          #workspaces button {
            padding: 0px 5px;
            background: transparent;
            color: ${c.fg4};
          }
          #workspaces button.active {
            color: ${c.bright_orange};
          }
          #workspaces button:hover {
            color: ${c.bright_orange};
          }

          #custom-launcher {
            font-size: 20px;
            color: ${c.bg0};
            background: ${c.green};
            padding: 0px 14px;
          }

          #pulseaudio, #cpu, #memory {
            padding: 0px 10px;
            background: ${c.bg2};
            color: ${c.bg0};
          }

          #battery, #custom-notification, #custom-nightlight,
          #custom-hyprbindings, #custom-power-menu {
            background: ${c.orange};
            color: ${c.bg0};
            padding: 0px 10px;
          }

          #tray {
            background: ${c.bg1};
            color: ${c.fg0};
            padding: 0px 10px;
          }

          #clock {
            font-weight: bold;
            padding: 0px 10px;
            color: ${c.bg0};
            background: ${c.aqua};
          }

          #custom-nightlight.active {
            color: ${c.bright_yellow};
          }
          #custom-nightlight.warmer {
            color: ${c.bright_red};
          }
        '';
      };
  };

  chosen = variables.waybarTheme or "gruvbox";
in
  themes.${chosen} or themes.gruvbox
