{
  username = "mugdad";
  timezone = "Asia/Riyadh";
  locale = "en_US.UTF-8";

  gitUser = "mugdad1";
  gitEmail = "mugdad02@tutamail.com";

  # Zen is the default browser; Chromium is the fallback for broken sites.
  browser = "zen-beta";
  terminal = "alacritty";
  launcher = "rofi";

  keyboardLayout = "us,ara";
  keyboardOptions = "grp:alt_shift_toggle";

  # Same desktop stack as the laptops since 2026-12-11: modules/core/user.nix
  # imports the whole modules/home tree only when `browser` exists, and that is
  # what he asked for ("with my config"). Keep these three in step with
  # apps/xdg.nix.
  # Chromium and the desktop apps are installed at the system level in
  # default.nix instead.
}
