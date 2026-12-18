{
  username = "mugdad";
  timezone = "Asia/Riyadh";
  locale = "en_US.UTF-8";

  gitUser = "mugdad1";
  gitEmail = "mugdad02@tutamail.com";

  # Hyprland's keybinds and the Cinnamon custom bindings read these. Chromium
  # stays the default browser (Super+B opens what is actually on the box); Zen
  # is installed via modules/home/apps/browser.nix as an alternative only.
  browser = "chromium";
  terminal = "alacritty";
  launcher = "rofi";

  # Name the home modules instead of importing the whole tree: the gruvbox
  # desktop, Hyprland/waybar/rofi/swaync, wallpaper assets, the fish setup, git
  # and Zen (install only; Chromium remains the default). VSCodium, Minecraft
  # and the rest of modules/home/apps stay off tower.
  homeModules = [
    ../../modules/home/desktop/variables.nix
    ../../modules/home/desktop/theme.nix
    ../../modules/home/desktop/osd.nix
    ../../modules/home/desktop/cinnamon.nix
    ../../modules/home/desktop/hyprland
    ../../modules/home/desktop/waybar
    ../../modules/home/desktop/rofi/rofi.nix
    ../../modules/home/desktop/swaync/swaync.nix
    ../../modules/home/desktop/wallpapers.nix
    ../../modules/home/terminal/fish.nix
    ../../modules/home/terminal/shell.nix
    ../../modules/home/terminal/cli.nix
    ../../modules/home/terminal/alacritty.nix
    ../../modules/home/apps/browser.nix
    ../../modules/home/apps/git.nix
    ../../scripts/default.nix
  ];

  keyboardLayout = "us,ara";
  keyboardOptions = "grp:alt_shift_toggle";
}
