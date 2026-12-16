# Blocky owns 127.0.0.1:53 and races every upstream in a group, taking the
# first answer. The two filtered profiles are queried over DoH (443) because
# the university's firewall drops DoT/DoQ; the laptops also ask the house
# resolver over the tailnet as a path that survives even when public DoH is
# blocked. That resolver is grandpa again since 2026-12-06: it is the wired,
# always-on box, while asus now runs the game server.
{
  host,
  lib,
  ...
}: let
  # The house resolver on the tailnet (grandpa since 2026-12-06).
  dnsBox = "100.92.132.38";

  # The box that serves as dnsBox must not ask itself.
  asked = host != "grandpa";
in {
  services.blocky = {
    enable = true;
    settings = {
      ports.dns = "127.0.0.1:53";

      upstreams = {
        init.strategy = "fast";
        groups.default =
          [
            "tcp-tls:cbf8aa.dns.nextdns.io"
            "quic://dns.adguard-dns.com"
          ]
          ++ lib.optionals asked [
            "tcp+udp:${dnsBox}"
          ];
      };

      # Plain DNS on purpose: these only resolve the DoH hostnames above and
      # need no certificate (DoH-by-IP fails with "no IP SANs").
      bootstrapDns =
        [
          {upstream = "tcp+udp:9.9.9.11";}
          {upstream = "tcp+udp:94.140.14.14";}
        ]
        ++ lib.optionals asked [
          {upstream = "tcp+udp:${dnsBox}";}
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
