{
  username = "mugdad";
  timezone = "Asia/Riyadh";
  locale = "en_US.UTF-8";

  gitUser = "mugdad1";
  gitEmail = "mugdad02@tutamail.com";

  keyboardLayout = "us,ara";
  keyboardOptions = "grp:alt_shift_toggle";

  # No browser/terminal/launcher on purpose: this host is a lean desktop.
  # modules/core/user.nix then imports only modules/home/apps/git.nix, so the
  # heavy Hyprland/Zen/Google-fonts home stack never touches a 2 GB machine.
  # Chromium and the desktop apps are installed at the system level in
  # default.nix instead.
}
