# Minecraft Forge 26.3 (Forge 66.1.9) server.
#
# Runs on asus since 2026-12-06: the i3-8xxxU is roughly twice the per-core
# speed of grandpa's i3-2120 and the world lives on an SSD. Players reach it
# over the Wi-Fi link, which now has its antennas attached (-52 dBm, zero
# retries).
#
# Forge has no nixpkgs package and its installer downloads libraries from
# maven.minecraftforge.net, so the installer runs once at first start
# (minecraft-forge-install.service) and the generated server is then launched
# by minecraft-forge.service. Everything after the initial install is local.
#
# Forge 26.3 requires Java >= 25: its unix_args.txt passes
# -XX:+UseCompactObjectHeaders, which only exists on modern JDKs.
{pkgs, ...}: let
  mcVersion = "26.3";
  forgeVersion = "66.1.9";
  dataDir = "/var/lib/minecraft";

  installer = pkgs.fetchurl {
    url = "https://maven.minecraftforge.net/net/minecraftforge/forge/${mcVersion}-${forgeVersion}/forge-${mcVersion}-${forgeVersion}-installer.jar";
    hash = "sha256-joZ5imRFTGJU7f58XWcHJJqeS4kZC15A1ZqTypAUOzE=";
  };

  # Managed declaratively: rewritten on every start.
  eulaFile = pkgs.writeText "eula.txt" ''
    eula=true
  '';

  serverProperties = pkgs.writeText "server.properties" ''
    motd=mugdad · Forge ${mcVersion}
    max-players=10
    view-distance=8
    simulation-distance=6
    difficulty=normal
    gamemode=survival
    # Household server: everyone plays on TLauncher with offline profiles and
    # nobody owns a Microsoft account, so Mojang session auth would reject
    # them. The whitelist is off too, so anyone who can reach the port can
    # join with any name (LAN / tailnet only).
    online-mode=false
    white-list=false
    # Friendly fire on (kids asked to be able to hit each other). Keep in step
    # with the runtime setting so a restart does not flip it back.
    pvp=true
    server-port=25565
    enable-command-block=false
    spawn-protection=0
    level-name=world
    # ChunkScan Java 26.4 #1 village seed (websearch 2026-12-24): plains
    # spawn with a village at spawn. Deleting the world regenerates this seed.
    level-seed=-3361685360695458093
  '';

  # 8 GiB on this box; leave room for the OS, Docker-free page cache and the
  # JVM's own metaspace.
  #
  # -Djava.net.preferIPv4Stack=true is load-bearing: the fleet runs with
  # net.ipv6.conf.all.disable_ipv6=1, and with IPv6 off Netty's wildcard bind
  # to *:25565 fails with "bind(..) failed with error(-97): Address family not
  # supported by protocol" (observed on grandpa 2026-12-06, and the sysctl is
  # the same here). Forcing IPv4 makes the listener bind 0.0.0.0 and the
  # server starts.
  jvmArgs = pkgs.writeText "user_jvm_args.txt" ''
    -Xms1G
    -Xmx4G
    -Djava.net.preferIPv4Stack=true
  '';

  # server.properties is rewritten from the store on every start, so the RCON
  # password cannot live in it. Keep it in /var/lib/minecraft/rcon.password
  # (mode 0600, owned by the minecraft user) and append the three rcon keys at
  # start. Absent file = RCON off, so a fresh checkout still boots.
  rconScript = pkgs.writeShellScript "minecraft-rcon-props" ''
    set -eu
    cd ${dataDir}
    if [ -s rcon.password ]; then
      {
        echo "enable-rcon=true"
        echo "rcon.port=25575"
        echo "rcon.password=$(cat rcon.password)"
      } >> server.properties
      echo "rcon: enabled on 25575"
    else
      echo "rcon: disabled (no rcon.password)"
    fi
  '';

  # Night Vision always (2026-12-23, his "make at allways"): the effect is
  # infinite, but @a only covers players online right now — joiners and
  # deaths (which clear effects) would lose it. A minutely timer reapplies
  # it over RCON, so everyone gets it within a minute. Runs as root so it
  # can read the 0600 password file; a down server is not a failure.
  nightVisionScript = pkgs.writeText "minecraft-night-vision.py" ''
    import socket, struct, sys, pathlib

    command = "effect give @a minecraft:night_vision infinite 0 true"
    password = pathlib.Path("/var/lib/minecraft/rcon.password").read_text().strip()

    def packet(rid, ptype, body):
        payload = struct.pack("<ii", rid, ptype) + body.encode() + b"\x00\x00"
        return struct.pack("<i", len(payload)) + payload

    def recv_packet(sock):
        raw = sock.recv(4)
        if len(raw) < 4:
            raise RuntimeError("connection closed")
        (size,) = struct.unpack("<i", raw)
        data = b""
        while len(data) < size:
            chunk = sock.recv(size - len(data))
            if not chunk:
                break
            data += chunk
        rid, ptype = struct.unpack_from("<ii", data, 0)
        body = data[8:].rstrip(b"\x00").decode("utf-8", "replace")
        return rid, ptype, body

    try:
        s = socket.create_connection(("127.0.0.1", 25575), timeout=10)
    except OSError as e:
        print(f"night-vision: server unreachable ({e}), skipping")
        sys.exit(0)
    s.sendall(packet(1, 3, password))
    rid, _, _ = recv_packet(s)
    if rid == -1:
        print("night-vision: RCON auth failed")
        sys.exit(1)
    s.sendall(packet(2, 2, command))
    _, _, body = recv_packet(s)
    # Players who already hold the infinite effect refuse a re-give
    # ("immune ... or has something stronger") — expected, stay quiet.
    if "Unable to apply" not in body:
        print(f"night-vision: {body!r}")
    s.close()
  '';

  installScript = pkgs.writeShellScript "minecraft-forge-install" ''
    set -eu
    cd ${dataDir}
    if [ -f libraries/net/minecraftforge/forge/${mcVersion}-${forgeVersion}/unix_args.txt ]; then
      echo "Forge ${mcVersion}-${forgeVersion} already installed"
      exit 0
    fi
    exec ${pkgs.jdk25}/bin/java -jar ${installer} --installServer .
  '';
in {
  # The game port is open on the LAN (household players) and tailnet. RCON is
  # admin-only, so it stays tailnet: an open RCON port on the LAN is a
  # password-guessing target with no rate limit.
  networking.firewall.allowedTCPPorts = [25565];
  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [25575];

  users.users.minecraft = {
    isSystemUser = true;
    group = "minecraft";
    home = dataDir;
    createHome = true;
    # Pinned: the world and libraries were copied from grandpa, and a rebuild
    # that removed and re-added this module must not renumber the owner.
    uid = 1005;
  };
  users.groups.minecraft = {gid = 1005;};

  systemd.services.minecraft-forge-install = {
    description = "Install Minecraft Forge ${mcVersion}-${forgeVersion}";
    wantedBy = ["multi-user.target"];
    before = ["minecraft-forge.service"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = "minecraft";
      Group = "minecraft";
      WorkingDirectory = dataDir;
      Environment = "HOME=${dataDir}";
      ExecStart = installScript;
    };
  };

  systemd.services.minecraft-forge = {
    description = "Minecraft Forge server (${mcVersion}-${forgeVersion})";
    wantedBy = ["multi-user.target"];
    wants = ["network-online.target"];
    requires = ["minecraft-forge-install.service"];
    after = ["network-online.target" "minecraft-forge-install.service"];
    serviceConfig = {
      Type = "simple";
      User = "minecraft";
      Group = "minecraft";
      WorkingDirectory = dataDir;
      ExecStartPre = [
        "${pkgs.coreutils}/bin/install -m 0644 ${eulaFile} eula.txt"
        "${pkgs.coreutils}/bin/install -m 0644 ${serverProperties} server.properties"
        rconScript
        "${pkgs.coreutils}/bin/install -m 0644 ${jvmArgs} user_jvm_args.txt"
      ];
      ExecStart = "${pkgs.jdk25}/bin/java @user_jvm_args.txt @libraries/net/minecraftforge/forge/${mcVersion}-${forgeVersion}/unix_args.txt nogui";
      Restart = "always";
      RestartSec = 10;
      TimeoutStopSec = 120;
    };
  };

  systemd.services.minecraft-night-vision = {
    description = "Keep Night Vision on all Minecraft players (RCON)";
    after = ["minecraft-forge.service"];
    wants = ["minecraft-forge.service"];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.python3}/bin/python3 ${nightVisionScript}";
    };
  };

  systemd.timers.minecraft-night-vision = {
    description = "Reapply Night Vision every minute";
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "minutely";
      Persistent = false;
      Unit = "minecraft-night-vision.service";
    };
  };
}
