# Hyprland animation presets ported/adapted from zaneyos (Lua API).
# Selected per host with `variables.hyprlandAnimation`; unknown/unset hosts
# keep the old flat "off" behavior.
rec {
  default = "dynamic";

  presets = {
    off = ''
      hl.config({
          animations = {
              enabled = false,
          },
      })
    '';

    # "Dynamic" - credit https://github.com/mylinuxforwork/dotfiles
    dynamic = ''
      hl.config({
          animations = {
              enabled = true,
          },
      })

      hl.curve("wind",   { type = "bezier", points = { {0.05, 0.9},  {0.1, 1.05} } })
      hl.curve("winIn",  { type = "bezier", points = { {0.1, 1.1},   {0.1, 1.1}  } })
      hl.curve("winOut", { type = "bezier", points = { {0.3, -0.3},  {0, 1}      } })
      hl.curve("liner",  { type = "bezier", points = { {1, 1},       {1, 1}      } })

      hl.animation({ leaf = "windows",     enabled = true, speed = 6, bezier = "wind",   style = "slide" })
      hl.animation({ leaf = "windowsIn",   enabled = true, speed = 6, bezier = "winIn",  style = "slide" })
      hl.animation({ leaf = "windowsOut",  enabled = true, speed = 5, bezier = "winOut", style = "slide" })
      hl.animation({ leaf = "windowsMove", enabled = true, speed = 5, bezier = "wind",   style = "slide" })
      hl.animation({ leaf = "border",      enabled = true, speed = 1, bezier = "liner" })
      hl.animation({ leaf = "fade",        enabled = true, speed = 10, bezier = "default" })
      hl.animation({ leaf = "workspaces",  enabled = true, speed = 5, bezier = "wind" })
    '';

    # "moving" - credit https://github.com/mylinuxforwork/dotfiles
    moving = ''
      hl.config({
          animations = {
              enabled = true,
          },
      })

      hl.curve("overshot", { type = "bezier", points = { {0.05, 0.9},  {0.1, 1.05}  } })
      hl.curve("smoothOut", { type = "bezier", points = { {0.5, 0},    {0.99, 0.99} } })
      hl.curve("smoothIn",  { type = "bezier", points = { {0.5, -0.5}, {0.68, 1.5}  } })

      hl.animation({ leaf = "windows",     enabled = true, speed = 5, bezier = "overshot",  style = "slide" })
      hl.animation({ leaf = "windowsOut",  enabled = true, speed = 3, bezier = "smoothOut" })
      hl.animation({ leaf = "windowsIn",   enabled = true, speed = 3, bezier = "smoothOut" })
      hl.animation({ leaf = "windowsMove", enabled = true, speed = 4, bezier = "smoothIn",  style = "slide" })
      hl.animation({ leaf = "border",      enabled = true, speed = 5, bezier = "default" })
      hl.animation({ leaf = "fade",        enabled = true, speed = 5, bezier = "smoothIn" })
      hl.animation({ leaf = "workspaces",  enabled = true, speed = 6, bezier = "default" })
    '';

    # "ml4w-fast" - credit https://github.com/mylinuxforwork/dotfiles
    ml4w-fast = ''
      hl.config({
          animations = {
              enabled = true,
          },
      })

      hl.curve("md3_decel", { type = "bezier", points = { {0.05, 0.7}, {0.1, 1} } })
      hl.curve("easeOutExpo", { type = "bezier", points = { {0.16, 1}, {0.3, 1} } })

      hl.animation({ leaf = "windows",        enabled = true, speed = 3,   bezier = "md3_decel",    style = "popin 60%" })
      hl.animation({ leaf = "border",         enabled = true, speed = 10,  bezier = "default" })
      hl.animation({ leaf = "fade",           enabled = true, speed = 2.5, bezier = "md3_decel" })
      hl.animation({ leaf = "workspaces",     enabled = true, speed = 3.5, bezier = "easeOutExpo", style = "slide" })
      hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3, bezier = "md3_decel",   style = "slidevert" })
    '';

    # "def" - original zaneyos default preset
    def = ''
      hl.config({
          animations = {
              enabled = true,
          },
      })

      hl.curve("wind",   { type = "bezier", points = { {-1.05, 0.9}, {0.1, 1.05} } })
      hl.curve("winIn",  { type = "bezier", points = { {-1.1, 1.1},  {0.1, 1.1}  } })
      hl.curve("winOut", { type = "bezier", points = { {-1.3, -0.3}, {0, 1}      } })
      hl.curve("liner",  { type = "bezier", points = { {0, 1},       {1, 1}      } })

      hl.animation({ leaf = "windows",     enabled = true, speed = 6, bezier = "wind",   style = "slide" })
      hl.animation({ leaf = "windowsIn",   enabled = true, speed = 6, bezier = "winIn",  style = "slide" })
      hl.animation({ leaf = "windowsOut",  enabled = true, speed = 5, bezier = "winOut", style = "slide" })
      hl.animation({ leaf = "windowsMove", enabled = true, speed = 5, bezier = "wind",   style = "slide" })
      hl.animation({ leaf = "border",      enabled = true, speed = 1, bezier = "liner" })
      hl.animation({ leaf = "fade",        enabled = true, speed = 10, bezier = "default" })
      hl.animation({ leaf = "workspaces",  enabled = true, speed = 5, bezier = "wind" })
    '';
  };

  get = name: presets.${name} or presets.off;
}
