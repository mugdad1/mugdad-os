# Immich — self-hosted photo backup, tailnet only (:2283). Moved to grandpa
# 2026-12-29 from the old asus module (14f7ac5), without the ML container.
#
# Photos and PostgreSQL live on the 1 TB Seagate at
# /srv/backup/server/immich: the 2008 root disk is slow and this is where the
# rest of the box's live service data already sits. Cache stays in
# /etc/immich/cache (small, regenerable).
#
# Machine learning is deliberately not deployed: the ML container holds
# models in RAM (gb-scale), which this 6 GiB box does not have to spare.
# Uploads, browsing and phone backup work without it; ML jobs just stay
# queued-off. Add the upstream immich-machine-learning service back to the
# compose below if wanted.
#
# No secret lives in the repo: /etc/immich/.env is generated on first
# start, mode 0600, with the database password. Read it with:
# sudo cat /etc/immich/.env
#
# Upstream compose is immich v4.0.1's release asset, lightly adapted:
# tailnet bind on the published port, ML service removed. Bump
# immichVersion together with a fresh upstream compose on upgrades.
{
  pkgs,
  variables,
  ...
}: let
  immichVersion = "v4.0.1";
  port = 2283;
  compose = ''
    #
    # WARNING: To install Immich, follow our guide: https://docs.immich.app/install/docker-compose
    #
    # Make sure to use the docker-compose.yml of the current release:
    #
    # https://github.com/immich-app/immich/releases/latest/download/docker-compose.yml
    #
    # The compose file on main may not be compatible with the latest release.

    name: immich

    services:
      immich-server:
        container_name: immich_server
        image: ghcr.io/immich-app/immich-server:''${IMMICH_VERSION:-release}
        # extends:
        #   file: hwaccel.transcoding.yml
        #   service: cpu # set to one of [nvenc, quicksync, rkmpp, vaapi, vaapi-wsl] for accelerated transcoding
        volumes:
          # Do not edit the next line. If you want to change the media storage location on your system, edit the value of UPLOAD_LOCATION in the .env file
          - ''${UPLOAD_LOCATION}:/data
          - ./cache:/cache
          - /etc/localtime:/etc/localtime:ro
        env_file:
          - .env
        ports:
          - '${variables.tailnetIP}:${toString port}:2283'
        depends_on:
          - redis
          - database
        restart: always
        healthcheck:
          disable: false

      redis:
        container_name: immich_redis
        image: docker.io/valkey/valkey:9@sha256:3add1a336a920ea54770a001ab6feb3da5fceea96a40373a3a2cd469b815f0b7
        healthcheck:
          test: redis-cli ping | grep -q PONG || exit 1
        restart: always

      database:
        container_name: immich_postgres
        image: ghcr.io/immich-app/postgres:19-vectorchord1.5.0
        environment:
          POSTGRES_PASSWORD: ''${DB_PASSWORD}
          POSTGRES_USER: ''${DB_USERNAME}
          POSTGRES_DB: ''${DB_DATABASE_NAME}
          POSTGRES_INITDB_ARGS: '--data-checksums'
          # Uncomment the DB_STORAGE_TYPE: 'HDD' var if your database isn't stored on SSDs
          # DB_STORAGE_TYPE: 'HDD'
        volumes:
          # Do not edit the next line. If you want to change the database storage location on your system, edit the value of DB_DATA_LOCATION in the .env file
          - ''${DB_DATA_LOCATION}:/var/lib/postgresql/data
        shm_size: 128mb
        restart: always
        healthcheck:
          disable: false
  '';
in {
  environment.etc."immich/docker-compose.yml".text = compose;

  systemd.services.immich = {
    description = "Immich photo backup (Docker Compose)";
    wantedBy = ["multi-user.target"];
    after = ["docker.service" "network-online.target" "tailscaled.service"];
    wants = ["docker.service" "network-online.target"];
    path = [
      pkgs.docker
      pkgs.openssl
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.iproute2
      pkgs.util-linux
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      # Binding to the tailnet IP fails if tailscale0 has no address yet.
      Restart = "on-failure";
      RestartSec = "15s";
      # The first start pulls three images; do not let the default 90 s
      # oneshot timeout kill it mid-pull.
      TimeoutStartSec = "15min";
    };
    script = ''
      # Wait for the tailnet address the compose file binds to.
      for _ in $(seq 1 60); do
        ip -4 addr show tailscale0 2> /dev/null | grep -q 'inet ' && break
        sleep 2
      done
      # /srv/backup is the 1 TB data disk (nofail mount): refuse to start
      # against the empty mountpoint dir on the root disk if it is missing.
      if ! mountpoint -q /srv/backup; then
        echo "immich: /srv/backup is not mounted - refusing to start" >&2
        exit 1
      fi
      mkdir -p /srv/backup/server/immich/upload /srv/backup/server/immich/postgres /etc/immich/cache
      if [ ! -f /etc/immich/.env ]; then
        umask 077
        db_pass=$(openssl rand -hex 24)
        {
          printf 'IMMICH_VERSION=%s\n' "${immichVersion}"
          printf 'UPLOAD_LOCATION=/srv/backup/server/immich/upload\n'
          printf 'DB_DATA_LOCATION=/srv/backup/server/immich/postgres\n'
          printf 'DB_PASSWORD=%s\n' "$db_pass"
          printf 'DB_USERNAME=postgres\n'
          printf 'DB_DATABASE_NAME=immich\n'
          printf 'TZ=Asia/Riyadh\n'
        } > /etc/immich/.env
        chmod 600 /etc/immich/.env
        echo "Immich: generated /etc/immich/.env (0600)"
      fi
      docker compose --project-directory /etc/immich -f /etc/immich/docker-compose.yml up -d
    '';
  };

  # Belt-and-braces next to the tailnet bind: the port only opens there.
  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [port];
}
