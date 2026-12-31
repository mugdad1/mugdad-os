{
  username = "mugdad";
  timezone = "Asia/Riyadh";
  locale = "en_US.UTF-8";

  gitUser = "mugdad1";
  gitEmail = "mugdad02@tutamail.com";

  # Zen is the default browser; Chromium is the fallback for broken sites.
  # Keep this in step with apps/xdg.nix.
  browser = "zen-beta";
  # Alacritty is the only terminal (foot removed 2026-11-28); it runs in both
  # Hyprland and Cinnamon X11.
  terminal = "alacritty";
  launcher = "rofi";

  keyboardLayout = "us,ara";
  keyboardOptions = "grp:alt_shift_toggle";

  # zaneyos ports, selected for this laptop only.
  hyprlandAnimation = "dynamic"; # off | dynamic | moving | ml4w-fast | def
  waybarTheme = "ddubs"; # gruvbox | ddubs | simple
}
