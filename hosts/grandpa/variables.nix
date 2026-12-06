{
  username = "mugdad";
  timezone = "Asia/Riyadh";
  locale = "en_US.UTF-8";

  gitUser = "mugdad1";
  gitEmail = "mugdad02@tutamail.com";

  # Tailnet address, used by the services that build absolute URLs in their
  # container config (Seafile's hostname, Invidious' domain).
  tailnetIP = "100.92.132.38";

  # No browser/terminal/launcher on purpose: this host is headless.
  # modules/core/user.nix imports only modules/home/apps/git.nix here, so the
  # git identity and aliases apply without pulling in the desktop home stack.
}
