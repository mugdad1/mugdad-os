# grandpa's snapshots: the 1 TB Seagate (ST1000LM035) at /srv/backup, plus a
# weekly hardlink snapshot of everything on this box that cannot be rebuilt
# from git.
#
# Hardlink snapshots, not restic: the payload is ~10 GB, so dedupe buys
# little, and there is no passphrase to lose. A snapshot restores with `cp`.
#
# Caveat, stated plainly: this drive now also holds the live service data
# (/srv/backup/server), so these snapshots protect against mistakes, bad
# migrations and deleted files — not against the drive itself failing. They
# are version history, not an off-device copy.
#
# The dumps come first and the files second: a logical dump is consistent, a
# live copy of MariaDB's ibdata is not.
{
  pkgs,
  username,
  ...
}: let
  dest = "/srv/backup/snapshots";
  keepRuns = 8;

  # Only what git and the cloud drive cannot give back. ~/seafile is on the
  # laptops too, so the file store here is the version history, not the copy.
  sources = [
    "/srv/backup/server/seafile/data" # Seafile libraries (MySQL is dumped separately)
    "/srv/backup/server/immich/upload" # Immich photos (Postgres is dumped separately)
    "/srv/backup/server/asus" # pulled: forgejo, gitea-mirror, tandoor-recipes, /etc/invidious
    "/etc/seafile" # seafile.env holds the MariaDB and admin passwords
    "/etc/machine-id"
    "/etc/ssh"
    "/var/lib/tailscale" # node identity; losing it re-authorises the box
    "/home/${username}/.ssh"
    "/home/${username}/.seafile-cli" # daemon token: no re-login needed
    "/home/${username}/.config/router-reboot" # router password, if copied over
    "/home/${username}/projects" # projects, should origin ever disappear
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
    # Test the volume root, not DEST: the snapshot directory is a plain
    # subdirectory now that the live service data shares this disk.
    if ! mountpoint -q "/srv/backup"; then
      echo "$(date '+%F %T') backup: /srv/backup not mounted (drive unplugged), skipping"
      exit 0
    fi
    # The snapshot directory is created on first use: the volume root now also
    # holds the live service data, so its only guaranteed child is the mount.
    mkdir -p "$DEST"
    if ! touch "$DEST/.writetest" 2> /dev/null; then
      echo "$(date '+%F %T') backup: $DEST is not writable" >&2
      exit 1
    fi
    rm -f "$DEST/.writetest"

    STAMP=$(date +%Y%m%d-%H%M%S)
    NEW="$DEST/$STAMP"
    mkdir -p "$NEW/dump"
    RC=0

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

    # Immich — the photos are snapshotted via SOURCES above; the database
    # gets a logical dump, never a live copy of pgdata.
    if docker inspect -f '{{.State.Running}}' immich_postgres 2> /dev/null | grep -q true; then
      if docker exec immich_postgres pg_dump -U postgres immich \
        > "$NEW/dump/immich.sql.tmp" 2> /dev/null && [ -s "$NEW/dump/immich.sql.tmp" ]; then
        mv "$NEW/dump/immich.sql.tmp" "$NEW/dump/immich.sql"
      else
        rm -f "$NEW/dump/immich.sql.tmp"
        echo "backup: immich dump failed" >&2
        RC=1
      fi
    else
      echo "  skip (container down): immich dump"
    fi

    # Forgejo, gitea-mirror and Invidious live on asus since 2026-12-15. Pull
    # their state over the tailnet first, so this job is still the only copy of
    # the fleet's git server. It runs as `mugdad` because root has no key for
    # asus; root tar on both ends is what preserves numeric owners.
    ASUS_MIRROR=/srv/backup/server/asus
    mkdir -p "$ASUS_MIRROR/var-lib" "$ASUS_MIRROR/etc"
    if ! sudo -u mugdad -H ssh -n -o BatchMode=yes -o ConnectTimeout=15 \
      asus.tailbc99bb.ts.net 'sudo tar -C /var/lib -cf - forgejo gitea-mirror' \
      | tar -C "$ASUS_MIRROR/var-lib" -xpf -; then
      echo "backup: forgejo/gitea-mirror pull from asus failed (snapshot is stale)" >&2
      RC=1
    fi
    if ! sudo -u mugdad -H ssh -n -o BatchMode=yes -o ConnectTimeout=15 \
      asus.tailbc99bb.ts.net 'sudo tar -C /etc -cf - invidious' \
      | tar -C "$ASUS_MIRROR/etc" -xpf -; then
      echo "backup: /etc/invidious pull from asus failed (snapshot is stale)" >&2
      RC=1
    fi

    # Tandoor Recipes — media and the generated SECRET_KEY env file are on
    # asus; its PostgreSQL database gets a logical dump, never a raw copy of
    # the cluster directory.
    if sudo -u mugdad -H ssh -n -o BatchMode=yes -o ConnectTimeout=15 \
      asus.tailbc99bb.ts.net 'sudo test -d /var/lib/tandoor-recipes'; then
      if ! sudo -u mugdad -H ssh -n -o BatchMode=yes -o ConnectTimeout=15 \
        asus.tailbc99bb.ts.net 'sudo tar -C /var/lib -cf - tandoor-recipes' \
        | tar -C "$ASUS_MIRROR/var-lib" -xpf -; then
        echo "backup: tandoor-recipes pull from asus failed (snapshot is stale)" >&2
        RC=1
      fi
      TANDOOR_SQL="$NEW/dump/tandoor.sql"
      if ! sudo -u mugdad -H ssh -n -o BatchMode=yes -o ConnectTimeout=15 \
        asus.tailbc99bb.ts.net \
        'sudo -u postgres /run/current-system/sw/bin/pg_dump --clean --if-exists tandoor_recipes' \
        > "$TANDOOR_SQL.tmp" 2> /dev/null || [ ! -s "$TANDOOR_SQL.tmp" ]; then
        rm -f "$TANDOOR_SQL.tmp"
        echo "backup: tandoor database dump failed" >&2
        RC=1
      else
        mv "$TANDOOR_SQL.tmp" "$TANDOOR_SQL"
      fi
    else
      echo "  skip (not deployed yet): tandoor-recipes"
    fi

    # Forgejo — .backup, never cp: a copy of a live SQLite file can be torn.
    if [ -f "$ASUS_MIRROR/var-lib/forgejo/data/forgejo.db" ]; then
      if ! sqlite3 "$ASUS_MIRROR/var-lib/forgejo/data/forgejo.db" \
        ".backup '$NEW/dump/forgejo.db'"; then
        echo "backup: forgejo.db backup failed" >&2
        RC=1
      fi
    fi

    # gitea-mirror — same SQLite rule; the repos themselves are on GitHub, so
    # this is the config (and the token in env) that would otherwise be retyped.
    if [ -f "$ASUS_MIRROR/var-lib/gitea-mirror/gitea-mirror.db" ]; then
      if ! sqlite3 "$ASUS_MIRROR/var-lib/gitea-mirror/gitea-mirror.db" \
        ".backup '$NEW/dump/gitea-mirror.db'"; then
        echo "backup: gitea-mirror.db backup failed" >&2
        RC=1
      fi
    fi

    # Invidious' postgres volume is copied as raw files in the mirror and is
    # not a consistent dump. That is acceptable: the instance's database held
    # no irreplaceable state (subscriptions live in the clients, and the 12-08
    # dump was already empty).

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
  # The mount itself lives in default.nix, next to the other host-level storage
  # decisions; this module only owns the snapshot job.

  systemd.services.backup-daily = {
    description = "Hardlink snapshot of grandpa's irreplaceable state";
    # util-linux carries `mountpoint`: a bare service PATH has almost nothing.
    path = with pkgs; [rsync coreutils findutils util-linux mariadb sqlite docker sudo openssh gnutar];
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
