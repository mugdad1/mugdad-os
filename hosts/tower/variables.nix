{
  username = "mugdad";
  timezone = "Asia/Riyadh";
  locale = "en_US.UTF-8";

  gitUser = "mugdad1";
  gitEmail = "mugdad02@tutamail.com";

  # Same desktop stack as the laptops: modules/core/user.nix imports the whole
  # modules/home tree only when `browser` exists. Keep these three in step with
  # apps/xdg.nix.
  browser = "zen-beta";
  terminal = "alacritty";
  launcher = "rofi";

  keyboardLayout = "us,ara";
  keyboardOptions = "grp:alt_shift_toggle";
}
