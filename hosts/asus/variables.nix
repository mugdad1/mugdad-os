{
  username = "mugdad";
  timezone = "Asia/Riyadh";
  locale = "en_US.UTF-8";

  gitUser = "mugdad1";
  gitEmail = "mugdad02@tutamail.com";

  # No tailnetIP: these services bind on all interfaces on purpose (his call,
  # 2026-12-15 — they do not have to be tailnet-only), so nothing here builds
  # an absolute URL from a hardcoded address. Forgejo and Invidious name
  # themselves with the stable MagicDNS host instead.

  # No browser/terminal/launcher on purpose: the desktop home stack needs them.
  # modules/core/user.nix imports only modules/home/apps/git.nix on headless
  # hosts, so git identity and aliases apply without a desktop.
}
