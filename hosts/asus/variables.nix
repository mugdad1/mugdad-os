{
  username = "mugdad";
  timezone = "Asia/Riyadh";
  locale = "en_US.UTF-8";

  gitUser = "mugdad1";
  gitEmail = "mugdad02@tutamail.com";

  # Tailnet address, used by the services that build absolute URLs in their
  # container config (Seafile's hostname, Invidious' domain).
  tailnetIP = "100.92.54.61";

  # No browser/terminal/launcher on purpose: the desktop home stack needs them.
  # modules/core/user.nix imports only modules/home/apps/git.nix on headless
  # hosts, so git identity and aliases apply without a desktop.
}
