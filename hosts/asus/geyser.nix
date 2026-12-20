# Geyser Standalone 2.12.2 (build 1344): lets Bedrock Edition phones/tablets/Windows join the Forge server in minecraft.nix.
#
# `transport: both` accepts NetherNet (Bedrock 26.60+; 19132 TCP signaling,
# 19133 UDP game traffic) and legacy RakNet (19132 UDP) so phones on either
# client version can connect. Geyser refuses to share one UDP port between
# them. No HTTPS is configured; built-in signaling stays plain HTTP.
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

  geyserJar = pkgs.fetchurl {
    name = "geyser-standalone-${geyserVersion}.jar";
    url = "https://download.geysermc.org/v2/projects/geyser/versions/${geyserVersion}/builds/${geyserBuild}/downloads/standalone";
    hash = "sha256-LeclgGr1MSTphHRY3XCtnV/qkbZ2ezZafaKonuiRuxM=";
  };

  # Geyser 2.12.2 builds its NetherNet HTTP status with PongData.Builder's
  # default onlineAuth=true and only sets selfSignedAuth from
  # validate-bedrock-login. Offline/cracked clients read onlineAuth=true as
  # "Xbox Live auth required" and abort before posting their SDP offer
  # ("Something went wrong"), even with validate-bedrock-login disabled.
  # Flip that default boolean to false in the class until Geyser exposes it.
  geyserJarPatched = pkgs.runCommand "geyser-standalone-${geyserVersion}-patched.jar" {
    nativeBuildInputs = [pkgs.python3];
  } ''
    python3 - ${geyserJar} "$out" <<'PY'
    import sys, zipfile

    src, dst = sys.argv[1], sys.argv[2]
    target = "org/cloudburstmc/netty/channel/nethernet/signaling/PongData$Builder.class"
    # iconst_1 -> iconst_0 for the default onlineAuth field in <init>.
    old = bytes.fromhex("2a04b500362a03b50039")
    new = bytes.fromhex("2a03b500362a03b50039")
    with zipfile.ZipFile(src) as zin, zipfile.ZipFile(dst, "w") as zout:
        for info in zin.infolist():
            data = zin.read(info.filename)
            if info.filename == target:
                assert data.count(old) == 1, "unexpected PongData.Builder bytecode"
                data = data.replace(old, new)
            zout.writestr(info, data)
    PY
  '';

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
  # RakNet, 19133 UDP is NetherNet gameplay.
  networking.firewall.allowedTCPPorts = [19132];
  networking.firewall.allowedUDPPorts = [19132 19133];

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
      ExecStart = "${pkgs.jdk25}/bin/java -Xms256M -Xmx512M -jar ${geyserJarPatched} --nogui";
      Restart = "always";
      RestartSec = 10;
      TimeoutStopSec = 30;
    };
  };
}
