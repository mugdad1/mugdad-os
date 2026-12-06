# asus-only additions to the shared server set in ../common/server-packages.nix.
#
# This host runs the Minecraft server and nothing else hosted: the web stack
# (study included) moved back to grandpa on 2026-12-06, so python3 is gone
# from here. `ac` and the rest of the shared set still come in — the AC
# ESP8266 is reachable over the LAN from either box.
{...}: {
  imports = [../common/server-packages.nix];
}
