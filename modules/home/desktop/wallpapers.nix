# Wallpaper assets and the symlink the wallpaper scripts swap. Shared so hosts
# with a trimmed home stack (tower) get the same set as the full-tree hosts.
{pkgs, ...}: {
  home.file."Pictures/wallpapers/others".source = pkgs.symlinkJoin {
    name = "wallpapers-others";
    paths = [
      ../../../assets/wallpapers/otherWallpaper/gruvbox
      ../../../assets/wallpapers/otherWallpaper/nixos
      ../../../assets/wallpapers/otherWallpaper/thinkpad
    ];
  };
}
