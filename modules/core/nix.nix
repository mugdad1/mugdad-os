{
  # Deploys fetch their whole closure over whatever link the target has, and
  # Nix's defaults wait forever on a stalled HTTPS connection. oldpc hit this
  # on its first Hyprland build (2026-12-11): the daemon sat in poll() with
  # 8 KB unread in the socket to cache.nixos.org and the store stopped growing
  # for minutes, which looks exactly like a slow compile. Give up quickly and
  # try again instead.
  nix.settings = {
    connect-timeout = 10;
    stalled-download-timeout = 15;
    download-attempts = 5;
  };
}
