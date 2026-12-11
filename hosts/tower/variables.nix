{
  username = "mugdad";
  timezone = "Asia/Riyadh";
  locale = "en_US.UTF-8";

  gitUser = "mugdad1";
  gitEmail = "mugdad02@tutamail.com";

  # No browser/terminal/launcher on purpose: this host uses the same lean home
  # tree as oldpc, so modules/core/user.nix imports only the git config. The
  # apps are installed at the system level in default.nix.

  keyboardLayout = "us,ara";
  keyboardOptions = "grp:alt_shift_toggle";
}
