# Daily snapshots of the Minecraft world onto the second disk.
#
# /var/lib/minecraft/world is live state that Nix does not own. Hardlink
# snapshots (rsync --link-dest) share unchanged region files with the previous
# snapshot; the server is put into save-off + save-all flush around the copy so
# the snapshot is consistent. Keep 14 days in /srv/storage/minecraft-backups.
{pkgs, ...}: let
  dest = "/srv/storage/minecraft-backups";
  keepRuns = 14;
  world = "/var/lib/minecraft/world";

  script = pkgs.writeShellScript "minecraft-world-backup" ''
    set -uo pipefail

    DEST=${dest}
    KEEP=${toString keepRuns}
    WORLD=${world}
    PASSWORD_FILE=/var/lib/minecraft/rcon.password

    if ! mountpoint -q /srv/storage; then
      echo "$(date '+%F %T') minecraft-backup: /srv/storage not mounted" >&2
      exit 1
    fi

    install -d -m 0750 "$DEST"

    export MCRCON_HOST=127.0.0.1
    export MCRCON_PORT=25575
    MCRCON_PASS=$(tr -d '\r\n' < "$PASSWORD_FILE")
    export MCRCON_PASS

    rcon() {
      mcrcon -c "$@"
    }

    RCON_OFF=0
    restore_saving() {
      if [ "$RCON_OFF" = 1 ]; then
        rcon "save-on" > /dev/null ||
          echo "$(date '+%F %T') minecraft-backup: save-on failed" >&2
      fi
    }
    trap restore_saving EXIT

    if systemctl is-active --quiet minecraft-forge.service; then
      # Freeze disk writes and flush everything still in memory before the
      # copy. A failure here aborts rather than snapping a torn world.
      if ! rcon "save-off" > /dev/null; then
        echo "$(date '+%F %T') minecraft-backup: save-off failed (RCON unreachable?)" >&2
        exit 1
      fi
      RCON_OFF=1
      if ! rcon "save-all flush" > /dev/null; then
        echo "$(date '+%F %T') minecraft-backup: save-all flush failed" >&2
        exit 1
      fi
    else
      echo "$(date '+%F %T') minecraft-backup: minecraft-forge is stopped; world is at rest"
    fi

    STAMP=$(date +%Y%m%d-%H%M%S)
    NEW="$DEST/$STAMP"
    mkdir -p "$NEW/world"

    PREV=$(readlink -f "$DEST/latest" 2> /dev/null || true)
    LINK=()
    if [ -n "$PREV" ] && [ -d "$PREV/world" ]; then
      LINK=(--link-dest="$PREV/world")
    fi

    if rsync -a --delete "''${LINK[@]}" "$WORLD/" "$NEW/world/"; then
      sync
      ln -sfn "$STAMP" "$DEST/latest"
      # Keep the newest $KEEP snapshots; older ones are removed, while shared
      # hardlinked blocks stay alive through the snapshots that remain.
      find "$DEST" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' |
        sort |
        head -n -"$KEEP" |
        while IFS= read -r old; do
          rm -rf -- "''${DEST:?}/$old"
        done
      echo "$(date '+%F %T') minecraft-backup: $STAMP ok"
    else
      rm -rf "$NEW"
      echo "$(date '+%F %T') minecraft-backup: rsync failed, snapshot discarded" >&2
      exit 1
    fi
  '';
in {
  systemd.services.minecraft-world-backup = {
    description = "Snapshot the Minecraft world to /srv/storage";
    path = with pkgs; [rsync coreutils findutils util-linux systemd mcrcon];
    serviceConfig = {
      Type = "oneshot";
      Nice = 19;
      IOSchedulingClass = "idle";
    };
    script = "${script}";
  };

  systemd.timers.minecraft-world-backup = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "*-*-* 04:30:00";
      Persistent = true;
      RandomizedDelaySec = "5m";
    };
  };
}
