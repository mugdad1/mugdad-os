# Seafile — open-source Filen alternative: central server, web UI, and
# desktop + Android/iOS sync clients. NixOS removed services.seafile in 25.11
# (unmaintained), so the official image runs under Docker, enabled in
# ./default.nix.
#
# Moved back from asus on 2026-12-06 with its data: /srv/backup/server/seafile (MariaDB
# tables + libraries) and /etc/seafile/seafile.env came across, so the
# existing accounts and files keep working.
#
# No secret lives in the repo: /etc/seafile/seafile.env is generated on first
# start, mode 0600, with a random MariaDB root password and admin password.
# Read them with: sudo cat /etc/seafile/seafile.env
{
  pkgs,
  variables,
  ...
}: let
  port = 8090;
  compose = ''
    name: seafile

    services:
      db:
        image: mariadb:10.11
        container_name: seafile-mysql
        restart: unless-stopped
        environment:
          MYSQL_ROOT_PASSWORD: ''${SEAFILE_DB_PASSWORD}
          MYSQL_LOG_CONSOLE: "true"
        volumes:
          - /srv/backup/server/seafile/mysql:/var/lib/mysql
        networks: [seafile-net]

      memcached:
        image: memcached:1.6
        container_name: seafile-memcached
        restart: unless-stopped
        entrypoint: memcached -m 256
        networks: [seafile-net]

      seafile:
        image: seafileltd/seafile-mc:13.0-latest
        container_name: seafile
        restart: unless-stopped
        # Docker writes its own DNAT rules and bypasses the NixOS firewall, so
        # a plain "8090:80" is reachable from the LAN. Bind the tailnet
        # address explicitly to keep it tailnet-only as intended.
        ports:
          - "${variables.tailnetIP}:${toString port}:80"
        volumes:
          - /srv/backup/server/seafile/data:/shared
        # seahub refuses to start if pids/seahub.pid names a dead process, and
        # that file lives in the container's writable layer, which survives a
        # `restart: unless-stopped`. An unclean shutdown therefore left the web
        # UI answering 502 until the pid was removed by hand (2026-11-21).
        # Runtime pids belong in tmpfs: a fresh container always starts clean.
        tmpfs:
          - /opt/seafile/pids
        # Watch seahub, not nginx: nginx stays up when gunicorn is dead, which
        # is how the 502 above stayed invisible.
        healthcheck:
          test: ["CMD-SHELL", "curl -fsS -o /dev/null http://127.0.0.1:8000/ || exit 1"]
          interval: 30s
          timeout: 5s
          retries: 3
          start_period: 120s
        environment:
          SEAFILE_MYSQL_DB_HOST: db
          SEAFILE_MYSQL_DB_PORT: "3306"
          SEAFILE_MYSQL_DB_USER: seafile
          SEAFILE_MYSQL_DB_PASSWORD: ''${SEAFILE_MYSQL_DB_PASSWORD}
          SEAFILE_MYSQL_DB_CCNET_DB_NAME: ccnet_db
          SEAFILE_MYSQL_DB_SEAFILE_DB_NAME: seafile_db
          SEAFILE_MYSQL_DB_SEAHUB_DB_NAME: seahub_db
          INIT_SEAFILE_MYSQL_ROOT_PASSWORD: ''${SEAFILE_DB_PASSWORD}
          JWT_PRIVATE_KEY: ''${JWT_PRIVATE_KEY}
          TIME_ZONE: Asia/Riyadh
          INIT_SEAFILE_ADMIN_EMAIL: mugdad02@tutamail.com
          INIT_SEAFILE_ADMIN_PASSWORD: ''${SEAFILE_ADMIN_PASSWORD}
          SEAFILE_SERVER_HOSTNAME: ${variables.tailnetIP}:${toString port}
          SEAFILE_SERVER_PROTOCOL: http
          CACHE_PROVIDER: memcached
          MEMCACHED_HOST: memcached
          MEMCACHED_PORT: "11211"
          ENABLE_NOTIFICATION_SERVER: "false"
          ENABLE_SEAFILE_AI: "false"
          ENABLE_FACE_RECOGNITION: "false"
          ENABLE_SEADOC: "false"
        depends_on: [db, memcached]
        networks: [seafile-net]

    networks:
      seafile-net:
  '';
in {
  environment.etc."seafile/docker-compose.yml".text = compose;

  systemd.services.seafile = {
    description = "Seafile file sync (Docker Compose)";
    wantedBy = ["multi-user.target"];
    after = ["docker.service" "network-online.target" "tailscaled.service"];
    wants = ["docker.service" "network-online.target"];
    path = [pkgs.docker pkgs.openssl pkgs.coreutils pkgs.iproute2];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      # Binding to the tailnet IP fails if tailscale0 has no address yet.
      Restart = "on-failure";
      RestartSec = "15s";
    };
    script = ''
      # Wait for the tailnet address the compose file binds to.
      for _ in $(seq 1 60); do
        ip -4 addr show tailscale0 2> /dev/null | grep -q 'inet ' && break
        sleep 2
      done
      if [ ! -f /etc/seafile/seafile.env ]; then
        umask 077
        db_pass=$(openssl rand -hex 24)
        db_user_pass=$(openssl rand -hex 24)
        admin_pass=$(openssl rand -base64 18 | tr -d '/+=')
        jwt_key=$(openssl rand -hex 24)
        printf 'SEAFILE_DB_PASSWORD=%s\nSEAFILE_ADMIN_PASSWORD=%s\nSEAFILE_MYSQL_DB_PASSWORD=%s\nJWT_PRIVATE_KEY=%s\n' \
          "$db_pass" "$admin_pass" "$db_user_pass" "$jwt_key" > /etc/seafile/seafile.env
        echo "Seafile: generated credentials at /etc/seafile/seafile.env (0600)"
      fi
      set -a
      . /etc/seafile/seafile.env
      set +a
      docker compose --project-directory /etc/seafile -f /etc/seafile/docker-compose.yml up -d
    '';
  };

  # Web UI is on the tailnet only, like the rest of this box's pages. The
  # compose file binds the tailnet address; this rule is belt-and-braces.
  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [port];
}
