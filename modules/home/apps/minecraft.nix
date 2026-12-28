{pkgs, ...}: let
  # Xaero's Minimap, Forge 26.3 build, pinned by hash. Fetched from Modrinth
  # rather than vendored: the mod is All Rights Reserved, so the repo carries
  # the URL + hash instead of a third-party binary.
  xaeros-minimap = pkgs.fetchurl {
    url = "https://cdn.modrinth.com/data/1bokaNcj/versions/ZhLKw14N/xaerominimap-forge-26.3-26.6.2.jar";
    hash = "sha256-oSUOzVCGQxhLKin2NCnf8t30nC8aLKXc6L3d0P32eRE=";
  };
in {
  # A Forge server cannot push client mods, so every laptop that wants the
  # minimap needs the jar in its own game directory. Symlinking it from the
  # Nix store keeps the install declarative and identical on all machines.
  # The file name matters: it is what the launcher and the mod list display.
  home.file.".minecraft/mods/xaerominimap-forge-26.3-26.6.2.jar" = {
    source = xaeros-minimap;
    force = true;
  };
}
