# Mealie — the family recipe box on :9000, LAN + tailnet (same posture as
# Forgejo, gitea-mirror and Invidious since 2026-12-15).
#
# Native NixOS service using SQLite in /var/lib/mealie. No PostgreSQL and no
# separate media server: Mealie serves its uploaded images and static UI
# itself, and nginx proxies the whole app at recipes.lan.
#
# Signup is off; the first-run admin account is changeme@example.com /
# MyPassword and Mealie forces a setup wizard on first login. The admin then
# sends invite links for mom and the sisters into the shared household.
{...}: let
  port = 9000;
in {
  services.mealie = {
    enable = true;
    listenAddress = "0.0.0.0";
    inherit port;
    # LAN + tailnet (no router forward), matching the other native services.
    openFirewall = true;
    settings = {
      # Used for PWA metadata and generated links.
      BASE_URL = "http://recipes.lan";
      ALLOW_SIGNUP = false;
      MAX_UPLOAD_SIZE_MB = 64;
    };
  };
}
