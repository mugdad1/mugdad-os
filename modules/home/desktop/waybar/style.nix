{variables, ...}: let
  custom = import ./theme.nix variables;
in {
  programs.waybar.style = custom.style;
}
