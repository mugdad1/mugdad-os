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
  # heavy Hyprland/Zen/Google-fonts home stack never touches this machine
  # (4 GB as of 2026-12-11, but still a 2009 Core 2 Duo).
  # Chromium and the desktop apps are installed at the system level in
  # default.nix instead.
}
