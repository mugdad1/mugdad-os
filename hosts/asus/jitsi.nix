# Jitsi Meet — browser voice/video for the Minecraft crew, tailnet only
# (https://asus.tailbc99bb.ts.net). Installed 2026-12-22 on his word:
# players join a room link in their phone/laptop browser, no app install
# and no account. No public exposure: every published port binds the
# tailnet address explicitly (Docker DNAT bypasses the NixOS firewall,
# cf. seafile.nix on grandpa).
#
# The stack is a plain upstream clone at /etc/jitsi (mutable state, like
# the old hand-run compose projects — update with git pull there). Two
# local edits live only in that clone and a pull may conflict/revert
# them; reapply after updating:
#   - docker-compose.yml: web ports bound to 100.92.54.61
#     ('100.92.54.61:${HTTP_PORT}:8000', ':8443') and the videobridge
#     UDP port likewise bound to the tailnet address.
#   - .env: PUBLIC_URL=https://asus.tailbc99bb.ts.net, HTTPS_PORT=443,
#     HTTP_PORT=8080, ENABLE_LETSENCRYPT=0, JVB_ADVERTISE_IPS=100.92.54.61,
#     CONFIG=/etc/jitsi/config, TZ=Asia/Riyadh; secrets from
#     gen-passwords.sh, file is 0600. Never commit .env anywhere.
#
# TLS is the same Let's Encrypt cert Geyser signaling uses
# (/var/lib/geyser/tls.crt|key, SAN asus.tailbc99bb.ts.net): the unit
# copies both into the web config keys on every start, so renewing that
# cert and restarting geyser + jitsi covers both. Current cert expires
# 2027-03-05.
{pkgs, ...}: {
  systemd.services.jitsi = {
    description = "Jitsi Meet voice/video (Docker Compose)";
    wantedBy = ["multi-user.target"];
    after = ["docker.service" "network-online.target" "tailscaled.service"];
    wants = ["docker.service" "network-online.target"];
    path = [
      pkgs.docker
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.iproute2
    ];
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
      mkdir -p /etc/jitsi/config/web/keys
      cp /var/lib/geyser/tls.crt /etc/jitsi/config/web/keys/cert.crt
      cp /var/lib/geyser/tls.key /etc/jitsi/config/web/keys/cert.key
      chmod 644 /etc/jitsi/config/web/keys/cert.crt
      chmod 600 /etc/jitsi/config/web/keys/cert.key
      # The jitsi images dropped root: containers run as uid 1000 and
      # refuse to start on root-owned config/storage dirs (web died on
      # the unreadable key copy, prosody on /var/lib/prosody).
      chown -R 1000:1000 /etc/jitsi/config
      docker compose --project-directory /etc/jitsi -f /etc/jitsi/docker-compose.yml up -d
    '';
  };

  # Belt-and-braces next to the tailnet binds: these ports open only on
  # tailscale0. 443 is the web UI + colibri-websocket media path, 10000/udp
  # is direct videobridge media, 8080 is the http->https redirect.
  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [
    443
    8080
  ];
  # The bridge runs in host networking (see the clone edits documented at
  # the top of this file), so its media socket binds every host interface;
  # the tailnet bind in compose is gone with the publish block. The router
  # NATs the WAN side, so this is LAN + tailnet reachability in practice.
  networking.firewall.allowedUDPPorts = [10000];
  # The jitsi bridge network: web proxies colibri-ws to the host-bound JVB
  # REST port through the gateway IP, which arrives on this interface.
  # Name is the docker network's bridge (stable while the network exists).
  networking.firewall.trustedInterfaces = ["br-c2d5cba3d0ec"];
}
