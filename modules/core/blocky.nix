# Blocky owns 127.0.0.1:53 and races every upstream in a group, taking the
# first answer. Upstream is Quad9 over DNS-over-TLS only (port 853, IP
# endpoints so no plaintext bootstrap lookup is needed).
{
  ...
}: {
  services.blocky = {
    enable = true;
    settings = {
      ports.dns = "127.0.0.1:53";

      upstreams = {
        init.strategy = "fast";
        groups.default = [
          "tcp-tls:9.9.9.9:853"
          "tcp-tls:149.112.112.112:853"
        ];
      };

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
