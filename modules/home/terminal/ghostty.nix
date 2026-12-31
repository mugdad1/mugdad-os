# Ghostty is installed as an alternative terminal (Alacritty remains the
# default in hosts/t480s/variables.nix). Ported from zaneyos' terminal setup
# and recolored with the local Gruvbox palette.
_: let
  c = (import ../../../lib/gruvbox.nix).raw;
in {
  programs.ghostty = {
    enable = true;
    enableFishIntegration = true;
    enableZshIntegration = true;

    settings = {
      theme = "gruvbox-mugdad";
      "font-family" = "Iosevka Nerd Font";
      "font-size" = 12;
      "window-padding-x" = 4;
      "window-padding-y" = 4;
      "background-opacity" = 1.0;
      "cursor-style" = "block";
      "mouse-hide-while-typing" = true;
      "copy-on-select" = "clipboard";
      "confirm-close-surface" = false;
      "window-decoration" = false;
    };

    themes."gruvbox-mugdad" = {
      palette = [
        "0=#${c.bg0}"
        "1=#${c.red}"
        "2=#${c.green}"
        "3=#${c.yellow}"
        "4=#${c.blue}"
        "5=#${c.purple}"
        "6=#${c.aqua}"
        "7=#${c.fg4}"
        "8=#${c.gray}"
        "9=#${c.bright_red}"
        "10=#${c.bright_green}"
        "11=#${c.bright_yellow}"
        "12=#${c.bright_blue}"
        "13=#${c.bright_purple}"
        "14=#${c.bright_aqua}"
        "15=#${c.fg0}"
      ];
      background = c.bg0_h;
      foreground = c.fg;
      cursor-color = c.fg0;
      selection-background = c.bg2;
      selection-foreground = c.fg0;
    };
  };
}
