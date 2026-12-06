{
  username = "mugdad";
  timezone = "Asia/Riyadh";
  locale = "en_US.UTF-8";

  gitUser = "mugdad1";
  gitEmail = "mugdad02@tutamail.com";

  # Zen is the default browser again (2026-12-05); Ladybird stays installed
  # as the secondary engine. Keep this in step with apps/xdg.nix.
  browser = "zen-beta";
  # Alacritty is the only terminal (foot removed 2026-11-28); it runs in both
  # Hyprland and Cinnamon X11.
  terminal = "alacritty";
  launcher = "rofi";

  keyboardLayout = "us,ara";
  keyboardOptions = "grp:alt_shift_toggle";
}
