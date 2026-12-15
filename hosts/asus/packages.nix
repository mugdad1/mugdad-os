# asus-only additions to the shared server set in ../common/server-packages.nix.
#
# Since 2026-12-15 this host runs Minecraft plus Forgejo, gitea-mirror and
# Invidious, so it is no longer the single-purpose game box; python3 still
# lives on grandpa, where `study` serves. `ac` and the rest of the shared set
# come in either way — the AC ESP8266 is reachable over the LAN from both boxes.
{...}: {
  imports = [../common/server-packages.nix];
}
