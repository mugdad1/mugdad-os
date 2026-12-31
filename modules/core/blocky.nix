# Blocky owns 127.0.0.1:53. Upstream is AdGuard DNS over QUIC only; plain
# bootstrap DNS resolves that hostname because /etc/resolv.conf points at
# blocky itself.
_: {
  services.blocky = {
    enable = true;
    settings = {
      ports.dns = "127.0.0.1:53";

      upstreams = {
        init.strategy = "fast";
        groups.default = [
          "quic://dns.adguard-dns.com"
        ];
      };

      bootstrapDns = [
        {upstream = "tcp+udp:94.140.14.14";}
        {upstream = "tcp+udp:94.140.15.15";}
      ];

      # Names for the fleet's web pages. Tailnet addresses on purpose: they
      # never move, while asus' Wi-Fi address is DHCP. Each host's nginx
      # answers :80 for its own names, so `http://forgejo.lan` needs no port.
      # IPv6 is off fleet-wide, so only A records exist.
      customDNS = {
        customTTL = "1h";
        filterUnmappedTypes = true;
        mapping = {
          "forgejo.lan" = "100.92.54.61";
          "gitea.lan" = "100.92.54.61";
          "invidious.lan" = "100.92.54.61";
          # LAN-only service: family phones on Wi-Fi use the home address,
          # no Tailscale app required. asus holds 192.168.8.40 by DHCP lease.
          "recipes.lan" = "192.168.8.40";
          "seafile.lan" = "100.92.132.38";
        };
      };

      caching = {
        minTime = "5m";
        maxTime = "30m";
        prefetching = true;
      };

      # Forward only the tailnet suffix to MagicDNS; everything else stays on
      # the default upstreams.
      conditional = {
        fallbackUpstream = false;
        mapping = {
          "tailbc99bb.ts.net" = "100.100.100.100";
        };
      };
    };
  };
}
