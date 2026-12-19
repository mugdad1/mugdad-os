# Geyser Standalone 2.12.2 (build 1344): lets Bedrock Edition phones/tablets/Windows join the Forge server in minecraft.nix.
#
# Bedrock 26.50+ uses NetherNet, so Geyser's `nethernet` transport is on:
# 19132 is used over BOTH TCP (built-in HTTP signaling) and UDP (game
# traffic). The old UDP-only RakNet setup would leave Bedrock unable to find
# the server. No HTTPS is configured; built-in signaling stays plain HTTP.
#
# The Java server is online-mode=false with offline profiles, so Geyser's java
# auth-type is `offline` too. STUN discovery is off and no router port is
# forwarded: this is the same LAN + tailnet reach as the Java port, not a
# public server. Forgejo/nginx keep port 80 and Geyser stays on its own port.
{pkgs, ...}: let
  geyserVersion = "2.12.2";
  geyserBuild = "1344";
  dataDir = "/var/lib/geyser";

  geyserJar = pkgs.fetchurl {
    name = "geyser-standalone-${geyserVersion}.jar";
    url = "https://download.geysermc.org/v2/projects/geyser/versions/${geyserVersion}/builds/${geyserBuild}/downloads/standalone";
    hash = "sha256-LeclgGr1MSTphHRY3XCtnV/qkbZ2ezZafaKonuiRuxM=";
  };

  # Geyser fills in the rest of the config with defaults on first start.
  # `stun-discovery: false` keeps it from advertising a WAN address; it
  # advertises this box's own LAN and Tailscale addresses for built-in HTTP
  # signaling.
  configFile = pkgs.writeText "geyser-config.yml" ''
    bedrock:
      address: 0.0.0.0
      port: 19132
      transport: nethernet
      signaling:
        mode: builtin
        stun-discovery: false
    java:
      address: 127.0.0.1
      port: 25565
      auth-type: offline
  '';
in {
  # Same firewall scope as the Java port in minecraft.nix (LAN + tailnet;
  # there is no router forward). NetherNet needs both protocols on 19132.
  networking.firewall.allowedTCPPorts = [19132];
  networking.firewall.allowedUDPPorts = [19132];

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
    serviceConfig = {
      Type = "simple";
      User = "geyser";
      Group = "geyser";
      WorkingDirectory = dataDir;
      ExecStartPre = "${pkgs.coreutils}/bin/install -m 0644 ${configFile} config.yml";
      # jdk25 is already in the system closure for the Forge server.
      ExecStart = "${pkgs.jdk25}/bin/java -Xms256M -Xmx512M -jar ${geyserJar} --nogui";
      Restart = "always";
      RestartSec = 10;
      TimeoutStopSec = 30;
    };
  };
}
