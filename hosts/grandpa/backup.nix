# grandpa's snapshots: the 1 TB Seagate (ST1000LM035) at /srv/backup, plus a
# weekly hardlink snapshot of everything on this box that cannot be rebuilt
# from git.
#
# Hardlink snapshots, not restic: the payload is ~10 GB, so dedupe buys
# little, and there is no passphrase to lose. A snapshot restores with `cp`.
#
# This drive also holds the live service data (/srv/backup/server), so these
# snapshots alone would not survive the drive failing. The latest complete
# snapshot is therefore mirrored to asus's otherwise-idle 500 GB HDD
# (/srv/storage/backups/grandpa/latest) after every successful run. That is an
# off-disk copy for both hosts, though both disks are still in the same house.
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
    "/srv/backup/server/asus" # pulled: forgejo, gitea-mirror, mealie, /etc/invidious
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

  # ssh as mugdad (root has no key for asus), for use as rsync's -e command.
  asusSsh = pkgs.writeShellScript "asus-ssh" ''
    exec ${pkgs.sudo}/bin/sudo -u mugdad -H ${pkgs.openssh}/bin/ssh \
      -o BatchMode=yes -o ConnectTimeout=15 "$@"
  '';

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

    # Forgejo, gitea-mirror, Mealie and Invidious live on asus since
    # 2026-12-15. Pull their state over the tailnet first, so this job is still
    # the only copy of the fleet's git server. It runs as `mugdad` because root
    # has no key for asus; root tar on both ends is what preserves numeric
    # owners.
    #
    # SQLite databases are NOT copied as raw files: they run in WAL mode and
    # change under tar ("file changed as we read it"). Tar excludes the live
    # db/-wal/-shm files and only exit >= 2 is fatal, and a consistent
    # `.backup` is streamed from asus into $NEW/dump instead.
    ASUS_MIRROR=/srv/backup/server/asus
    mkdir -p "$ASUS_MIRROR/var-lib" "$ASUS_MIRROR/etc"

    # $1 remote db path, $2 local dump path. sqlite3 .backup on the live host
    # handles WAL, and quick_check proves the streamed copy is readable.
    backup_asus_sqlite() {
      local remote_db="$1" out="$2"
      # asus' login shell is fish, so feed a small bash script to `bash -s`.
      if printf '%s\n' \
          'set -e' \
          't=$(mktemp)' \
          "trap 'rm -f \"\$t\"' EXIT" \
          "sudo -n sqlite3 '$remote_db' \".backup \$t\"" \
          'cat "$t"' \
        | sudo -u mugdad -H ssh -o BatchMode=yes -o ConnectTimeout=15 \
          asus.tailbc99bb.ts.net 'sudo -n bash -s' > "$out.tmp"; then
        if [ -s "$out.tmp" ] \
          && [ "$(sqlite3 "$out.tmp" 'pragma quick_check;')" = "ok" ]; then
          mv "$out.tmp" "$out"
          return
        fi
      fi
      rm -f "$out.tmp"
      echo "backup: $remote_db dump from asus failed" >&2
      RC=1
    }

    # exit 1 from tar just means a non-database file changed while reading
    # live state; only exit 2 (fatal) or a failed local extract is an error.
    sudo -u mugdad -H ssh -n -o BatchMode=yes -o ConnectTimeout=15 \
      asus.tailbc99bb.ts.net 'sudo tar -C /var/lib \
        --exclude=forgejo/data/forgejo.db \
        --exclude=forgejo/data/forgejo.db-wal \
        --exclude=forgejo/data/forgejo.db-shm \
        --exclude=gitea-mirror/gitea-mirror.db \
        --exclude=gitea-mirror/gitea-mirror.db-wal \
        --exclude=gitea-mirror/gitea-mirror.db-shm \
        -cf - forgejo gitea-mirror' \
      | tar -C "$ASUS_MIRROR/var-lib" -xpf -
    ps=("''${PIPESTATUS[@]}")
    if [ "''${ps[0]}" -gt 1 ] || [ "''${ps[1]}" -ne 0 ]; then
      echo "backup: forgejo/gitea-mirror pull from asus failed (snapshot is stale)" >&2
      RC=1
    elif [ "''${ps[0]}" -eq 1 ]; then
      echo "  note: some forgejo/gitea-mirror files changed while reading (live data)"
    fi
    # Drop stale raw copies left in the mirror by older runs.
    rm -f "$ASUS_MIRROR/var-lib/forgejo/data/forgejo.db" \
      "$ASUS_MIRROR/var-lib/forgejo/data/forgejo.db-wal" \
      "$ASUS_MIRROR/var-lib/forgejo/data/forgejo.db-shm" \
      "$ASUS_MIRROR/var-lib/gitea-mirror/gitea-mirror.db" \
      "$ASUS_MIRROR/var-lib/gitea-mirror/gitea-mirror.db-wal" \
      "$ASUS_MIRROR/var-lib/gitea-mirror/gitea-mirror.db-shm"

    if ! sudo -u mugdad -H ssh -n -o BatchMode=yes -o ConnectTimeout=15 \
      asus.tailbc99bb.ts.net 'sudo tar -C /etc -cf - invidious' \
      | tar -C "$ASUS_MIRROR/etc" -xpf -; then
      echo "backup: /etc/invidious pull from asus failed (snapshot is stale)" >&2
      RC=1
    fi

    backup_asus_sqlite /var/lib/forgejo/data/forgejo.db "$NEW/dump/forgejo.db"
    backup_asus_sqlite /var/lib/gitea-mirror/gitea-mirror.db "$NEW/dump/gitea-mirror.db"

    # Mealie — recipe images and its SQLite database live on asus under
    # /var/lib/private/mealie; /var/lib/mealie is a symlink that tar stored as
    # a symlink, so its contents were silently skipped before. Pull the real
    # directory (replacing the stale symlink) and stream a .backup of the db.
    if sudo -u mugdad -H ssh -n -o BatchMode=yes -o ConnectTimeout=15 \
      asus.tailbc99bb.ts.net 'sudo test -d /var/lib/private/mealie'; then
      rm -rf "$ASUS_MIRROR/var-lib/mealie"
      sudo -u mugdad -H ssh -n -o BatchMode=yes -o ConnectTimeout=15 \
        asus.tailbc99bb.ts.net 'sudo tar -C /var/lib/private \
          --exclude=mealie/mealie.db \
          --exclude=mealie/mealie.db-wal \
          --exclude=mealie/mealie.db-shm \
          --exclude=mealie/mealie.log \
          -cf - mealie' \
        | tar -C "$ASUS_MIRROR/var-lib" -xpf -
      ps=("''${PIPESTATUS[@]}")
      if [ "''${ps[0]}" -gt 1 ] || [ "''${ps[1]}" -ne 0 ]; then
        echo "backup: mealie pull from asus failed (snapshot is stale)" >&2
        RC=1
      elif [ "''${ps[0]}" -eq 1 ]; then
        echo "  note: some mealie files changed while reading (live data)"
      fi
      backup_asus_sqlite /var/lib/private/mealie/mealie.db "$NEW/dump/mealie.db"
    else
      echo "  skip (not deployed yet): mealie"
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
      # Off-disk mirror onto asus's 500 GB HDD: only the latest complete
      # snapshot, not version history (that stays here).
      if rsync -aH --delete -e "${asusSsh}" --rsync-path="sudo -n rsync" \
        "$NEW/" asus.tailbc99bb.ts.net:/srv/storage/backups/grandpa/latest/; then
        echo "$(date '+%F %T') backup: $STAMP ok"
      else
        echo "backup: off-disk copy to asus failed" >&2
        RC=1
      fi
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
