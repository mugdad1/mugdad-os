# Forgejo — self-hosted git on :3000, LAN + tailnet (his call 2026-12-15: it
# does not have to be tailnet-only).
#
# Moved here from grandpa on 2026-12-15 because Forgejo was grandpa's single
# worst boot unit (96 s) and it is pure random I/O: SQLite, migrations, LFS on
# a 2008-era 5400 rpm platter. asus has the fleet's only SSD. The data came
# across with `rsync -aHAX --numeric-ids`, so the uid stays pinned at 1002 to
# keep the SQLite state readable.
_: {
  users.users.forgejo.uid = 1002;
  users.groups.forgejo.gid = 1002;

  services.forgejo = {
    enable = true;
    settings = {
      server = {
        DOMAIN = "asus.tailbc99bb.ts.net";
        ROOT_URL = "http://asus.tailbc99bb.ts.net:3000/";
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
    stateDir = "/var/lib/forgejo";
  };

  # Open on the LAN and the tailnet on purpose. Registration is still open, so
  # treat every device on this Wi-Fi as a possible account — that is the
  # trade-off he accepted when he said this does not have to be tailnet-only.
  networking.firewall.allowedTCPPorts = [3000];
}
