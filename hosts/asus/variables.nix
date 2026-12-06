{
  username = "mugdad";
  timezone = "Asia/Riyadh";
  locale = "en_US.UTF-8";

  gitUser = "mugdad1";
  gitEmail = "mugdad02@tutamail.com";

  # No tailnetIP: the services that build absolute URLs (Seafile, Invidious)
  # moved to grandpa on 2026-12-06 and read theirs from its variables.nix.

  # No browser/terminal/launcher on purpose: the desktop home stack needs them.
  # modules/core/user.nix imports only modules/home/apps/git.nix on headless
  # hosts, so git identity and aliases apply without a desktop.
}
