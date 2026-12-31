# Kitty is installed alongside Ghostty as an alternative terminal; Alacritty
# stays the default. Palette from lib/gruvbox.nix, layout patterns from zaneyos.
_: let
  c = (import ../../../lib/gruvbox.nix).raw;
in {
  programs.kitty = {
    enable = true;
    font = {
      name = "Iosevka Nerd Font";
      size = 12;
    };

    settings = {
      background_opacity = "1.0";
      enable_audio_bell = false;
      confirm_os_window_close = 0;
      cursor_shape = "block";
      scrollback_lines = 10000;
      window_padding_width = 4;
      foreground = "#${c.fg}";
      background = "#${c.bg0_h}";
      selection_background = "#${c.bg2}";
      selection_foreground = "#${c.fg0}";
      cursor = "#${c.fg0}";
      color0 = "#${c.bg0}";
      color1 = "#${c.red}";
      color2 = "#${c.green}";
      color3 = "#${c.yellow}";
      color4 = "#${c.blue}";
      color5 = "#${c.purple}";
      color6 = "#${c.aqua}";
      color7 = "#${c.fg4}";
      color8 = "#${c.gray}";
      color9 = "#${c.bright_red}";
      color10 = "#${c.bright_green}";
      color11 = "#${c.bright_yellow}";
      color12 = "#${c.bright_blue}";
      color13 = "#${c.bright_purple}";
      color14 = "#${c.bright_aqua}";
      color15 = "#${c.fg0}";
    };
  };
}
