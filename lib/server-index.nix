# The fleet's service list, declared once and rendered to the HTML index that
# nginx serves on grandpa. Add a service here and a rebuild publishes it.
{
  g ? import ./gruvbox.nix,
}: let
  inherit (builtins) concatStringsSep filter length map;
  optionalString = cond: str:
    if cond
    then str
    else "";
  c = g.raw;

  # The boxes that host web pages, in the order their sections appear.
  # All of them live on grandpa since the 2026-12-06 host swap.
  hosts = [
    {
      name = "grandpa";
      ip = "100.92.132.38";
    }
    {
      name = "asus";
      ip = "100.92.54.61";
    }
  ];

  # name · host · port · what it is.
  services = [
    {
      name = "cv";
      host = "grandpa";
      port = "80";
      desc = "Mugdad's CV / portfolio site";
      url = "http://100.92.132.38/cv/";
    }
    {
      name = "seafile";
      host = "grandpa";
      port = "8090";
      desc = "self-hosted file sync — web ui + desktop/mobile apps (the open Filen alternative)";
    }
    {
      name = "invidious";
      host = "asus";
      port = "8092";
      desc = "self-hosted YouTube front end + API — FreeTube / NewPipe / web ui";
      note = "lan + tailnet";
    }
    {
      name = "immich";
      host = "grandpa";
      port = "2283";
      desc = "photo backup — phone app + web ui, library on the 1 TB data disk";
      note = "tailnet only";
    }
    {
      name = "jitsi meet";
      host = "grandpa";
      port = "443";
      desc = "voice/video rooms — open a room link, e.g. /minecraftcrew";
      url = "https://grandpa.tailbc99bb.ts.net/";
      note = "tailnet only";
    }
    {
      name = "forgejo";
      host = "asus";
      port = "3000";
      desc = "git, self-hosted — replaced gitea";
      note = "lan + tailnet";
    }
    {
      name = "gitea mirror";
      host = "asus";
      port = "4321";
      desc = "github → forgejo mirroring, native systemd";
      note = "lan + tailnet";
    }
    {
      name = "recipes";
      host = "asus";
      port = "9000";
      desc = "family recipe box — photos, ingredients, steps, WhatsApp share";
      note = "lan + tailnet";
    }
    {
      name = "searxng";
      host = "grandpa";
      port = "8888";
      desc = "private metasearch, json api enabled — zen's search engine";
    }
  ];

  # `first = true` entries are hoisted to the top of their host's table, the
  # rest keep their order.
  sorted = entries:
    (filter (s: s.first or false) entries)
    ++ (filter (s: !(s.first or false)) entries);

  # `url` wins over the generated host:port when an entry needs an absolute link.
  row = h: s: let
    href = s.url or "http://${h.ip}:${s.port}";
  in ''<tr><td><a href="${href}">${s.name}</a></td><td>${s.desc}</td><td class="m">:${s.port}${optionalString (s ? note) " ${s.note}"}</td></tr>'';

  section = h: let
    entries = sorted (filter (s: s.host == h.name) services);
  in
    if entries == []
    then ""
    else ''
      <h2>${h.name} &mdash; ${h.ip}</h2>
      <table>
      ${concatStringsSep "\n" (map (row h) entries)}
      </table>'';

  tables = concatStringsSep "\n" (map section hosts);
in ''
  <!doctype html>
  <meta charset="utf-8">
  <title>server</title>
  <style>
   body{background:#${c.bg0_h};color:#${c.fg};font:15px/1.6 ui-monospace,SFMono-Regular,Menlo,monospace;max-width:760px;margin:48px auto;padding:0 20px}
   h1{color:#${c.bright_green};font-size:22px;font-weight:600}
   h2{color:#${c.bright_green};font-size:16px;font-weight:600;margin:28px 0 6px}
   a{color:#${c.bright_blue};text-decoration:none}
   a:hover{text-decoration:underline}
   td{padding:5px 18px 5px 0;vertical-align:top}
   .m{color:#${c.gray}}
   tr:first-child a{color:#${c.bright_yellow};font-weight:700}
   hr{border:0;border-top:1px solid #${c.bg2};margin:26px 0}
  </style>
  <h1>mugdad &mdash; Server</h1>
  <p class="m">generated from <b>~/mugdad-os/lib/server-index.nix</b> &mdash; do not edit by hand; nginx on grandpa serves this page (a rebuild is the publish).</p>
  <p class="m">${toString (length services)} services have a page. Everything else is described below the tables &mdash; a link only appears here if the port actually answers.</p>
  ${tables}
  <hr>
  <p class="m"><b>seafile-client</b> &mdash; a systemd daemon, not a web service: it keeps the Seafile library two-way synced into <b>~/seafile</b>. Check it with <b>systemctl status seafile-client</b>.</p>
  <p class="m"><b>minecraft</b> &mdash; asus (<b>100.92.54.61:25565</b>): Forge 26.3 / 66.1.9, 10 slots, vanilla survival. TCP, not a web page, so it has no row above. Bedrock phones join via Geyser &mdash; Friends &gt; LAN Games (relay over the tailnet).</p>
  <p class="m">tailscaled runs as a system service (systemd, <b>tailscaled.service</b>), no web ui.</p>
  <hr>
  <p class="m">blocky is dns on <b>0.0.0.0:53</b> on grandpa and asus — bound on every interface so loopback and the tailnet both answer; the firewall, not the bind, is what keeps the LAN out. Never web-published.</p>
''
