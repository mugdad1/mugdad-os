# Geyser Standalone 2.12.2 (build 1344): lets Bedrock Edition phones/tablets/Windows join the Forge server in minecraft.nix.
#
# `transport: both` accepts NetherNet (Bedrock 26.60+; 19132 TCP signaling,
# 19133 UDP game traffic) and legacy RakNet (19132 UDP) so phones on either
# client version can connect. Geyser refuses to share one UDP port between
# them. Built-in signaling uses HTTPS with the Let's Encrypt certificate for
# asus.tailbc99bb.ts.net (Bedrock clients probe HTTPS first and require the
# server name to match; plain HTTP is rejected when a certificate is set).
#
# Bedrock 26.71 clients without a Microsoft account (e.g. cracked APKs) refuse
# direct "Add Server" joins: they GET /v1/join, then stop without posting an
# SDP offer. LAN Games joins (UDP 7551 discovery, UDP 19134 WebRTC) do work on
# those clients, so this service runs a locally built jar with LAN discovery
# added back (see geyserLanJar below). Tailscale does not carry LAN broadcast
# discovery, so geyser-lan-relay.service (below) forwards Geyser's discovery
# replies unicast to each online Tailscale peer, letting remote phones see
# and join the server from Friends > LAN Games over the tailnet.
#
# The Java server is online-mode=false with offline profiles, so Geyser's java
# auth-type is `offline` too. Bedrock login validation is disabled as well so
# self-signed (offline/cracked) Bedrock clients are accepted; that trades away
# Bedrock username-spoofing protection, acceptable only because this stays on
# LAN + tailnet. STUN discovery is off and no router port is
# forwarded: this is the same LAN + tailnet reach as the Java port, not a
# public server. Forgejo/nginx keep port 80 and Geyser stays on its own port.
{pkgs, ...}: let
  geyserVersion = "2.12.2";
  geyserBuild = "1344";
  dataDir = "/var/lib/geyser";

  # Locally built jar, upstream 2.12.2-b1344 (git-master-6445847) plus:
  # - NetherNet LAN discovery (UDP 7551 queries answered, game WebRTC on
  #   UDP 19134) via Cloudburst Network PR115 classes and a patched
  #   NetherNetServer; upstream 1344 does not start LAN discovery.
  # - PongData.Builder default onlineAuth flipped to false. Upstream sets
  #   onlineAuth=true and only derives selfSignedAuth from
  #   validate-bedrock-login; offline/cracked clients read onlineAuth=true
  #   as "Xbox Live auth required" and abort before posting their SDP
  #   offer ("Something went wrong"), even with validation disabled.
  # The jar already sits in dataDir on asus (state persists across
  # generations). TODO: build it from source in Nix instead of shipping a
  # prebuilt jar in state.
  geyserLanJar = "${dataDir}/geyser-standalone-${geyserVersion}-lan.jar";

  # Forwards LAN discovery replies to Tailscale peers; see the script header.
  relayScript = pkgs.writeText "geyser-lan-relay.py" (builtins.readFile ./geyser-lan-relay.py);

  # Geyser fills in the rest of the config with defaults on first start.
  # `stun-discovery: false` keeps it from advertising a WAN address; it
  # advertises this box's own LAN and Tailscale addresses for built-in HTTP
  # signaling.
  configFile = pkgs.writeText "geyser-config.yml" ''
    bedrock:
      address: 0.0.0.0
      port: 19132
      webrtc-port: 19133
      transport: both
      signaling:
        mode: builtin
        stun-discovery: false
        builtin:
          https:
            certificate: /var/lib/geyser/tls.crt
            private-key: /var/lib/geyser/tls.key
    java:
      address: 127.0.0.1
      port: 25565
      auth-type: offline
    advanced:
      bedrock:
        # Match auth-type: offline; accepts self-signed/cracked Bedrock logins.
        validate-bedrock-login: false
  '';
in {
  # Same firewall scope as the Java port in minecraft.nix (LAN + tailnet;
  # there is no router forward). 19132 TCP is signaling; 19132 UDP is
  # RakNet, 19133 UDP is NetherNet gameplay, 7551 UDP is LAN discovery
  # queries, 19134 UDP is LAN-discovery NetherNet gameplay.
  networking.firewall.allowedTCPPorts = [19132];
  networking.firewall.allowedUDPPorts = [19132 19133 7551 19134];

  users.users.geyser = {
    isSystemUser = true;
    group = "geyser";
    home = dataDir;
    createHome = true;
  };
  users.groups.geyser = {};

  systemd.services.geyser = {
    description = "Geyser Standalone (${geyserVersion}-b${geyserBuild})";
    wantedBy = ["multi-user.target"];
    wants = ["network-online.target" "minecraft-forge.service"];
    after = ["network-online.target" "minecraft-forge.service"];
    # NetherNet's bundled libdatachannel-java.so dynamically links OpenSSL.
    # NixOS doesn't put it on the default library search path, so expose it.
    environment = {
      LD_LIBRARY_PATH = "${pkgs.openssl.out}/lib";
    };
    serviceConfig = {
      Type = "simple";
      User = "geyser";
      Group = "geyser";
      WorkingDirectory = dataDir;
      ExecStartPre = "${pkgs.coreutils}/bin/install -m 0644 ${configFile} config.yml";
      # jdk25 is already in the system closure for the Forge server.
      # LAN discovery defaults on in the lan jar; pass it explicitly anyway.
      ExecStart = "${pkgs.jdk25}/bin/java -DgeyserLanDiscovery=true -Xms256M -Xmx512M -jar ${geyserLanJar} --nogui";
      Restart = "always";
      RestartSec = 10;
      TimeoutStopSec = 30;
    };
  };

  # Asks Geyser's LAN discovery socket for a fresh signed reply every cycle
  # and forwards it verbatim to each online Tailscale peer at UDP 7551, so
  # remote Bedrock phones see this server under Friends > LAN Games despite
  # Tailscale not carrying broadcast discovery. Runs as root so it can query
  # the local tailscaled status; it only sends UDP and prints logs.
  systemd.services.geyser-lan-relay = {
    description = "Forward Geyser LAN discovery replies to Tailscale peers (UDP 7551)";
    wantedBy = ["multi-user.target"];
    wants = ["geyser.service" "network-online.target"];
    after = ["geyser.service" "network-online.target"];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.python3}/bin/python3 ${relayScript}";
      Restart = "always";
      RestartSec = 10;
    };
  };
}
