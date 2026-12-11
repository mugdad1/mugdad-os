{
  username = "mugdad";
  timezone = "Asia/Riyadh";
  locale = "en_US.UTF-8";

  gitUser = "mugdad1";
  gitEmail = "mugdad02@tutamail.com";

  # Hyprland's keybinds and the greetd session wrappers read these. The browser
  # is the chromium already installed at the system level, so Super+B opens
  # what is actually on the box instead of pulling another browser in.
  browser = "chromium";
  terminal = "alacritty";
  launcher = "rofi";

  # He asked for Hyprland "with my config" and the fish setup — not the app
  # suite, so name the modules instead of importing the whole home tree: the
  # gruvbox theming, the Hyprland/waybar/rofi/swaync/wallpaper stack and the
  # fish shell. Zen, the flatpak apps, vscodium, minecraft and the rest of
  # modules/home/apps stay off this 4 GB Core 2 box.
  homeModules = [
    ../../modules/home/desktop/variables.nix
    ../../modules/home/desktop/theme.nix
    ../../modules/home/desktop/osd.nix
    ../../modules/home/desktop/cinnamon.nix
    ../../modules/home/desktop/hyprland
    ../../modules/home/desktop/waybar
    ../../modules/home/desktop/rofi/rofi.nix
    ../../modules/home/desktop/swaync/swaync.nix
    ../../modules/home/terminal/fish.nix
    ../../modules/home/terminal/shell.nix
    ../../modules/home/terminal/cli.nix
    ../../modules/home/terminal/alacritty.nix
    ../../modules/home/apps/git.nix
    ../../scripts/default.nix
  ];

  keyboardLayout = "us,ara";
  keyboardOptions = "grp:alt_shift_toggle";
}
