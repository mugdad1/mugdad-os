# Forgejo — self-hosted git, tailnet-only on :3000.
#
# Moved back from asus on 2026-12-06 as part of the host swap: the always-on
# web stack lives here again, while the Minecraft server took asus's SSD and
# newer CPU. /var/lib/forgejo came across with `rsync -aHAX --numeric-ids`, so
# the uid stays pinned at 1002 to keep the SQLite state readable.
_: {
  users.users.forgejo.uid = 1002;
  users.groups.forgejo.gid = 1002;

  services.forgejo = {
    enable = true;
    settings = {
      server = {
        DOMAIN = "100.92.132.38";
        ROOT_URL = "http://100.92.132.38:3000/";
        HTTP_PORT = 3000;
        LANDING_PAGE = "explore";
      };
      service = {
        # Open so the first account becomes admin; close it after first login.
        DISABLE_REGISTRATION = false;
        REQUIRE_SIGNIN_VIEW = false;
      };
      repository.DEFAULT_BRANCH = "main";
    };
    database.type = "sqlite3";
    stateDir = "/srv/backup/server/forgejo";
  };

  # Reachable over the tailnet only, like the header says. Opening this on
  # every interface put an open-registration git server on the LAN.
  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [3000];
}
