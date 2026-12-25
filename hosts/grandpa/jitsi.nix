# Jitsi Meet — browser voice/video for the Minecraft crew, tailnet only
# (https://grandpa.tailbc99bb.ts.net/<room>). Moved here from asus on
# 2026-12-23 (row 371): on asus the bridge sat behind Docker NAT and ICE
# media kept terminating seconds after connecting, and asus is to focus
# on Minecraft. Here the bridge runs in host networking (below) on a
# wired box that is not the game server.
#
# The stack is a plain upstream clone at /etc/jitsi (mutable state —
# update with git pull there). Local edits that a pull may conflict with,
# reapply after updating:
#   - docker-compose.yml: jvb `network_mode: host` with extra_hosts
#     prosody + xmpp.meet.jitsi -> 172.30.0.10, its ports block removed;
#     web extra_hosts jvb -> 172.30.0.1 (bridge gateway; the bridge
#     itself is host-bound); web ports bound to the tailnet address;
#     prosody pinned at 172.30.0.10; meet.jitsi subnet pinned
#     172.30.0.0/16. Host networking is what kills the Docker-NAT ICE
#     problem: the bridge binds UDP 10000 on the host interfaces
#     directly and advertises the LAN + tailnet host candidates.
#   - .env: PUBLIC_URL=https://grandpa.tailbc99bb.ts.net, HTTPS_PORT=443,
#     HTTP_PORT=8082 (web must NOT take 8080: the host-networked JVB
#     binds host 8080 itself — 2026-12-25 BindException fix),
#     ENABLE_LETSENCRYPT=0, CONFIG=/etc/jitsi/config,
#     TZ=Asia/Riyadh, JITSI_IMAGE_VERSION=stable-11653,
#     JVB_DISABLE_STUN=1, JVB_ADVERTISE_PRIVATE_CANDIDATES=true,
#     JICOFO_REST_PORT=8889 (SearXNG owns 8888 on this box);
#     secrets from gen-passwords.sh, file is 0600. Never commit .env.
#
# TLS is a Tailscale-issued LE cert for grandpa.tailbc99bb.ts.net in
# config/web/keys (cert.crt/cert.key): renew with
# `tailscale cert grandpa.tailbc99bb.ts.net` in that dir, re-copy to
# cert.{crt,key}, then `systemctl restart jitsi`.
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
      Restart = "on-failure";
      RestartSec = "15s";
    };
    script = ''
      # Wait for the tailnet address the web publish binds to.
      for _ in $(seq 1 60); do
        ip -4 addr show tailscale0 2> /dev/null | grep -q 'inet ' && break
        sleep 2
      done
      # The jitsi images dropped root: containers run as uid 1000 and
      # refuse to start on root-owned config dirs (prosody dies on
      # /var/lib/prosody, web cannot read a root-owned key copy).
      chown -R 1000:1000 /etc/jitsi/config
      docker compose --project-directory /etc/jitsi -f /etc/jitsi/docker-compose.yml up -d
    '';
  };

  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [
    443
    8082
  ];
  # Host-networked bridge binds UDP 10000 on every host interface;
  # the router NATs the WAN side, so this is LAN + tailnet in practice.
  networking.firewall.allowedUDPPorts = [10000];
  # The jitsi bridge network: web proxies colibri-ws to the host-bound
  # JVB REST port through the gateway IP, arriving on this interface.
  # Bridge name is the docker network id prefix (stable while the
  # network exists; a network recreate renames it).
  networking.firewall.trustedInterfaces = ["br-4148a8e8e327"];
}
