{
  variables,
  lib,
  ...
}: let
  t = variables.terminal;
  b = variables.browser;
  l = variables.launcher;

  # `-- @bind ...` comments are extracted by scripts/list-keybinds.sh to build
  # the rofi keybind cheatsheet (SUPER + slash, or the Waybar 󱕴 module).
  workspaceBinds = lib.concatStringsSep "\n" (map (i: let
      key = toString (lib.mod i 10);
    in ''
      hl.bind(mod .. " + ${key}",         hl.dsp.focus({ workspace = ${toString i} })) -- @bind SUPER + ${key} - Switch to workspace ${toString i}
      hl.bind(mod .. " + SHIFT + ${key}", hl.dsp.window.move({ workspace = ${toString i} })) -- @bind SUPER + SHIFT + ${key} - Move window to workspace ${toString i}
    '')
    (lib.range 1 10));
in ''
  ---------------------
  ---- KEYBINDINGS ----
  ---------------------

  local mod = "SUPER"

  -- App launchers (same list as sway)
  hl.bind(mod .. " + Return",       hl.dsp.exec_cmd("${t}")) -- @bind SUPER + Return - Open terminal
  hl.bind("ALT + Return",           hl.dsp.exec_cmd("${t}")) -- @bind ALT + Return - Open terminal
  hl.bind(mod .. " + B",            hl.dsp.exec_cmd("${b}")) -- @bind SUPER + B - Open browser
  hl.bind(mod .. " + D",            hl.dsp.exec_cmd("toggle-rofi ${l} -show drun")) -- @bind SUPER + D - App launcher
  hl.bind(mod .. " + SHIFT + D",    hl.dsp.exec_cmd("nwg-displays")) -- @bind SUPER + SHIFT + D - Display settings
  hl.bind(mod .. " + E",            hl.dsp.exec_cmd("nemo")) -- @bind SUPER + E - File manager
  hl.bind(mod .. " + W",            hl.dsp.exec_cmd("wallpaper-picker")) -- @bind SUPER + W - Wallpaper picker
  hl.bind(mod .. " + N",            hl.dsp.exec_cmd("swaync-client -t -sw")) -- @bind SUPER + N - Notifications
  hl.bind(mod .. " + X",            hl.dsp.exec_cmd("web-search")) -- @bind SUPER + X - Web search
  hl.bind(mod .. " + Y",            hl.dsp.exec_cmd("yt-audio")) -- @bind SUPER + Y - YouTube audio
  hl.bind(mod .. " + slash",        hl.dsp.exec_cmd("list-keybinds")) -- @bind SUPER + / - Show this keybind cheatsheet

  -- Window management
  hl.bind(mod .. " + Q",            hl.dsp.window.close()) -- @bind SUPER + Q - Close window
  hl.bind(mod .. " + F",            hl.dsp.window.fullscreen()) -- @bind SUPER + F - Toggle fullscreen
  hl.bind(mod .. " + space",        hl.dsp.window.float({ action = "toggle" })) -- @bind SUPER + Space - Toggle floating
  hl.bind(mod .. " + SHIFT + B",    hl.dsp.exec_cmd("toggle-waybar")) -- @bind SUPER + SHIFT + B - Toggle Waybar
  hl.bind(mod .. " + SHIFT + R",    hl.dsp.reload_config()) -- @bind SUPER + SHIFT + R - Reload Hyprland config

  -- Focus / move / resize (same keys as sway)
  hl.bind(mod .. " + K",            hl.dsp.focus({ direction = "up" })) -- @bind SUPER + K - Focus up
  hl.bind(mod .. " + J",            hl.dsp.focus({ direction = "down" })) -- @bind SUPER + J - Focus down
  hl.bind(mod .. " + SHIFT + K",    hl.dsp.window.move({ direction = "up" })) -- @bind SUPER + SHIFT + K - Move window up
  hl.bind(mod .. " + SHIFT + J",    hl.dsp.window.move({ direction = "down" })) -- @bind SUPER + SHIFT + J - Move window down
  hl.bind(mod .. " + L",            hl.dsp.window.resize({ x = 10, y = 0, relative = true })) -- @bind SUPER + L - Resize right
  hl.bind(mod .. " + H",            hl.dsp.window.resize({ x = -10, y = 0, relative = true })) -- @bind SUPER + H - Resize left

  -- Lock and power
  hl.bind(mod .. " + Escape",         hl.dsp.exec_cmd("hyprlock")) -- @bind SUPER + Escape - Lock screen
  hl.bind("ALT + Escape",             hl.dsp.exec_cmd("hyprlock && systemctl suspend")) -- @bind ALT + Escape - Lock and suspend
  hl.bind(mod .. " + SHIFT + Escape", hl.dsp.exec_cmd("power-menu")) -- @bind SUPER + SHIFT + Escape - Power menu
  hl.bind(mod .. " + F7",             hl.dsp.exec_cmd("toggle-screen")) -- @bind SUPER + F7 - Toggle screen output

  -- Screenshots
  hl.bind("Print",                   hl.dsp.exec_cmd("screenshot --save")) -- @bind Print - Screenshot to file
  hl.bind(mod .. " + Print",         hl.dsp.exec_cmd("screenshot --copy")) -- @bind SUPER + Print - Screenshot to clipboard
  hl.bind(mod .. " + SHIFT + Print", hl.dsp.exec_cmd("screenshot --swappy")) -- @bind SUPER + SHIFT + Print - Screenshot and annotate

  -- Media and clipboard
  hl.bind("XF86AudioPlay",        hl.dsp.exec_cmd("playerctl play-pause"), { locked = true }) -- @bind XF86AudioPlay - Play/pause media
  hl.bind("XF86AudioNext",        hl.dsp.exec_cmd("playerctl next"),       { locked = true }) -- @bind XF86AudioNext - Next track
  hl.bind("XF86AudioPrev",        hl.dsp.exec_cmd("playerctl previous"),   { locked = true }) -- @bind XF86AudioPrev - Previous track
  hl.bind("XF86AudioStop",        hl.dsp.exec_cmd("playerctl stop"),       { locked = true }) -- @bind XF86AudioStop - Stop media
  hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("swayosd-client --output-volume mute-toggle"), { locked = true }) -- @bind XF86AudioMute - Mute output
  hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("toggle-mic"),           { locked = true }) -- @bind XF86AudioMicMute - Mute microphone
  hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("swayosd-client --brightness +5"),    { locked = true, repeating = true }) -- @bind XF86MonBrightnessUp - Brightness up
  hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("swayosd-client --brightness -5"),    { locked = true, repeating = true }) -- @bind XF86MonBrightnessDown - Brightness down
  hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("swayosd-client --output-volume +2"), { locked = true, repeating = true }) -- @bind XF86AudioRaiseVolume - Volume up
  hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("swayosd-client --output-volume -2"), { locked = true, repeating = true }) -- @bind XF86AudioLowerVolume - Volume down

  hl.bind(mod .. " + V", hl.dsp.exec_cmd([[toggle-rofi sh -c "cliphist list | ${l} -dmenu -theme-str 'window {width: 50%;} listview {columns: 1;}' | cliphist decode | wl-copy"]])) -- @bind SUPER + V - Clipboard history

  -- Workspaces
  ${workspaceBinds}

  hl.bind(mod .. " + Tab",        hl.dsp.focus({ workspace = "m+1" })) -- @bind SUPER + Tab - Next workspace
  hl.bind(mod .. " + SHIFT + Tab", hl.dsp.focus({ workspace = "m-1" })) -- @bind SUPER + SHIFT + Tab - Previous workspace

  -- Mouse: mod+drag moves, mod+right-drag resizes (sway floating_modifier)
  hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true }) -- @bind SUPER + Left drag - Move window
  hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true }) -- @bind SUPER + Right drag - Resize window
''
