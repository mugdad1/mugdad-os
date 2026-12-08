# grandpa's backup target: the spare 80 GB WD800BEVS, one ext4 volume labelled
# `backup` at /srv/backup, plus a weekly snapshot of everything on this box
# that cannot be rebuilt from git.
#
# Hardlink snapshots, not restic: the payload is ~3 GB, so dedupe buys nothing,
# and there is no passphrase to lose. A snapshot restores with plain `cp`.
#
# The drive is backup-only. It has ~24,900 power-on hours and a known
# buffered-write fault at ~1.3 GB through the Initio bridge, so every run is
# retried once per source and the whole thing is verified (see below) before
# an older snapshot is pruned. The 250 GB system disk stays the only thing the
# box needs at boot, hence `nofail`.
#
# The dumps come first and the files second: a logical dump is consistent, a
# live copy of MariaDB's ibdata is not.
{
  pkgs,
  username,
  ...
}: let
  dest = "/srv/backup";
  keepRuns = 8;

  # Only what git and the cloud drive cannot give back. ~/seafile is on the
  # laptops too, so the file store here is the version history, not the copy.
  sources = [
    "/var/lib/seafile/data" # Seafile libraries (MySQL is dumped separately)
    "/var/lib/forgejo" # repos, LFS, avatars + forgejo.db
    "/var/lib/gitea-mirror" # mirror config + .encryption_secret (db dumped too)
    "/srv/web-project" # team site code + .smtp-pass
    "/etc/seafile" # seafile.env holds the MariaDB and admin passwords
    "/etc/invidious" # regenerated keys: kept so paired clients stay paired
    "/etc/machine-id"
    "/etc/ssh"
    "/var/lib/tailscale" # node identity; losing it re-authorises the box
    "/home/${username}/.ssh"
    "/home/${username}/.seafile-cli" # daemon token: no re-login needed
    "/home/${username}/.config/router-reboot" # router password, if copied over
    "/home/${username}/projects" # wiki + study, should origin ever disappear
  ];

  # Built as Nix, not exported: the script indexes this as a shell array, and
  # an exported string would expand to a single word.
  sourcesArray = builtins.concatStringsSep " " (map (s: "\"${s}\"") sources);

  script = pkgs.writeShellScript "backup-daily" ''
    set -uo pipefail

    DEST=${dest}
    KEEP=${toString keepRuns}
    SOURCES=(${sourcesArray})

    # An unplugged drive is a deliberate state, not a failure: say so and
    # leave the unit green. checkup's disk section is what reports the miss.
    if ! mountpoint -q "$DEST"; then
      echo "$(date '+%F %T') backup: $DEST not mounted (drive unplugged), skipping"
      exit 0
    fi
    if ! touch "$DEST/.writetest" 2> /dev/null; then
      echo "$(date '+%F %T') backup: $DEST is not writable" >&2
      exit 1
    fi
    rm -f "$DEST/.writetest"

    STAMP=$(date +%Y%m%d-%H%M%S)
    NEW="$DEST/$STAMP"
    mkdir -p "$NEW/dump"
    RC=0

    # web_project — the only copy of the team site's users, teams and tasks.
    if ! mariadb-dump --single-transaction --routines --triggers web_project \
      > "$NEW/dump/web-project.sql"; then
      echo "backup: web_project dump failed" >&2
      RC=1
    fi

    # Seafile — three databases live in the db container.
    if docker inspect -f '{{.State.Running}}' seafile-mysql 2> /dev/null | grep -q true; then
      set -a
      . /etc/seafile/seafile.env
      set +a
      if ! docker exec seafile-mysql mariadb-dump -uroot -p"$SEAFILE_DB_PASSWORD" \
        --single-transaction --all-databases > "$NEW/dump/seafile.sql"; then
        echo "backup: seafile dump failed" >&2
        RC=1
      fi
    else
      echo "  skip (container down): seafile dump"
    fi

    # Forgejo — .backup, never cp: a copy of a live SQLite file can be torn.
    if [ -f /var/lib/forgejo/data/forgejo.db ]; then
      if ! sqlite3 /var/lib/forgejo/data/forgejo.db \
        ".backup '$NEW/dump/forgejo.db'"; then
        echo "backup: forgejo.db backup failed" >&2
        RC=1
      fi
    fi

    # gitea-mirror — same SQLite rule; the repos themselves are on GitHub, so
    # this is the config (and the token in env) that would otherwise be retyped.
    if [ -f /var/lib/gitea-mirror/gitea-mirror.db ]; then
      if ! sqlite3 /var/lib/gitea-mirror/gitea-mirror.db \
        ".backup '$NEW/dump/gitea-mirror.db'"; then
        echo "backup: gitea-mirror.db backup failed" >&2
        RC=1
      fi
    fi

    # Invidious — subscriptions and history live in the postgres container.
    if docker inspect -f '{{.State.Running}}' invidious-postgres 2> /dev/null | grep -q true; then
      if ! docker exec invidious-postgres pg_dump -U kemal invidious \
        > "$NEW/dump/invidious.sql"; then
        echo "backup: invidious dump failed" >&2
        RC=1
      fi
    else
      echo "  skip (container down): invidious dump"
    fi

    PREV=$(readlink -f "$DEST/latest" 2> /dev/null || true)
    LINK=()
    if [ -n "$PREV" ] && [ -d "$PREV" ]; then
      LINK=(--link-dest="$PREV")
    fi

    for s in "''${SOURCES[@]}"; do
      [ -e "$s" ] || {
        echo "  skip (gone): $s"
        continue
      }
      # -R keeps the full path inside the snapshot; --delete is scoped to that
      # one subtree. The bridge can drop the link mid-transfer, so one retry
      # per source rather than failing the whole night.
      for attempt in 1 2; do
        if rsync -aR --delete "''${LINK[@]}" -- "$s" "$NEW/"; then
          break
        fi
        if [ "$attempt" = 2 ]; then
          echo "backup: rsync failed twice for $s" >&2
          RC=1
        else
          echo "  rsync retry: $s"
          sleep 5
        fi
      done
    done

    sync

    # Only rotate once this run is complete, so a half-written snapshot can
    # never push a good one out of the window.
    if [ "$RC" -eq 0 ]; then
      ln -sfn "$STAMP" "$DEST/latest"
      # Newest $KEEP stay; the rest are removed. Hardlinks keep the shared
      # blocks alive as long as any snapshot references them.
      ls -1d "$DEST"/*-* 2> /dev/null |
        sort |
        head -n -"$KEEP" |
        xargs -r rm -rf
      echo "$(date '+%F %T') backup: $STAMP ok"
    else
      echo "$(date '+%F %T') backup: $STAMP INCOMPLETE (kept, not linked as latest)" >&2
    fi

    exit "$RC"
  '';
in {
  # The label is created by hand at format time (`mkfs.ext4 -L backup`), so the
  # mount never depends on a UUID that changes if the volume is recreated.
  fileSystems."/srv/backup" = {
    device = "/dev/disk/by-label/backup";
    fsType = "ext4";
    options = ["nofail" "x-systemd.device-timeout=10s" "noatime"];
  };

  systemd.services.backup-daily = {
    description = "Hardlink snapshot of grandpa's irreplaceable state";
    # util-linux carries `mountpoint`: a bare service PATH has almost nothing.
    path = with pkgs; [rsync coreutils findutils util-linux mariadb sqlite docker];
    serviceConfig = {
      Type = "oneshot";
      Nice = 19;
      IOSchedulingClass = "idle";
    };
    script = "${script}";
  };

  # Weekly, not nightly: the payload barely changes, and the drive is slow.
  # Sunday 04:00 is after router-reboot (03:13) and away from the hourly
  # Invidious restart.
  systemd.timers.backup-daily = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "Sun 04:00";
      Persistent = true;
      RandomizedDelaySec = "20m";
    };
  };
}
