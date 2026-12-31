{
  inputs,
  pkgs,
  ...
}: let
  c = (import ../../../lib/gruvbox.nix).css;
in {
  imports = [
    inputs.nix-index-database.homeModules.nix-index
  ];

  programs = {
    nix-index = {
      enable = true;
      symlinkToCacheHome = true;
      enableFishIntegration = true;
    };

    nix-index-database.comma.enable = true;
  };

  home.packages = with pkgs; [
    ## File management
    eza # ls replacement
    ncdu # disk usage analyzer
    duf # friendlier `df`
    dust # faster `du`
    fd # find alternative (used by fzf)
    ripgrep # recursive grep (rg)
    ripgrep-all # search inside pdfs/zips/etc. (rga)
    dnsutils # dig / host
    file # show file type info
    ripdrag # drag-and-drop from terminal
    unzip
    zip
    p7zip
    tree
    wget
    vivid # LS_COLORS generator (gruvbox-dark wired in shell init)
    tealdeer # tldr man pages
    glow # render markdown in the terminal
    ## Media / processing
    ffmpeg
    yt-dlp
    deno
    nodejs
    pamixer # pulseaudio cli mixer
    playerctl # media player controller
    swappy # screenshot editor
    udiskie # auto-mounter for removable media

    ## System / debugging
    binutils
    brightnessctl
    entr # run command on file change
    jq
    killall
    strace
    libnotify
    socat
    wl-clipboard # wayland clipboard
    xdg-utils
    payload_dumper
    ## Misc
    just # command runner
    cliamp
    poweralertd
    rsync # sync/copy

    ## Nix
    nvd # Nix/NixOS package version diff tool
    nix-output-monitor # Processes output of Nix commands to show helpful and pretty information
  ];

  # TUI file manager with cd-on-exit (`yy`) and git-aware browsing.
  programs.yazi = {
    enable = true;
    shellWrapperName = "yy";
    enableFishIntegration = true;

    settings = {
      # Patterns ported from zaneyos yazi config.
      mgr = {
        show_hidden = true;
        sort_dir_first = true;
        ratio = [1 4 3];
        title_format = "Yazi: {cwd}";
      };
      preview = {
        max_width = 2000;
        max_height = 2000;
        wrap = "no";
        tab_size = 2;
      };
      plugin.prepend_fetchers = [
        {
          url = "*";
          run = "git";
          group = "git";
        }
        {
          url = "*/";
          run = "git";
          group = "git";
        }
      ];
    };

    # Gruvbox palette (lib/gruvbox.nix) instead of zaneyos' catppuccin flavor.
    theme = {
      manager = {
        cwd = {fg = c.bright_orange;};
        hovered = {
          fg = c.bg0;
          bg = c.bright_yellow;
        };
        preview_title = {fg = c.fg0;};
        preview_dim = {fg = c.gray;};
        preview_label = {
          fg = c.bg0;
          bg = c.aqua;
        };
        tab_active = {
          fg = c.bg0;
          bg = c.bright_orange;
        };
        tab_inactive = {
          fg = c.fg4;
          bg = c.bg1;
        };
        border_style = {fg = c.bg3;};
      };
      status = {
        mode_normal = {
          fg = c.bg0;
          bg = c.bright_green;
        };
        mode_select = {
          fg = c.bg0;
          bg = c.bright_yellow;
        };
        mode_unset = {
          fg = c.bg0;
          bg = c.bright_red;
        };
        permissions_separator = {fg = c.bg3;};
      };
      mode = {
        normal_main = {
          fg = c.bg0;
          bg = c.bright_green;
        };
        normal_alt = {
          fg = c.bright_green;
          bg = c.bg1;
        };
        select_main = {
          fg = c.bg0;
          bg = c.bright_yellow;
        };
        select_alt = {
          fg = c.bright_yellow;
          bg = c.bg1;
        };
        unset_main = {
          fg = c.bg0;
          bg = c.bright_red;
        };
        unset_alt = {
          fg = c.bright_red;
          bg = c.bg1;
        };
      };
      filetype.rules = [
        {
          mime = "image/*";
          fg = c.bright_aqua;
        }
        {
          mime = "video/*";
          fg = c.bright_yellow;
        }
        {
          mime = "audio/*";
          fg = c.bright_purple;
        }
        {
          mime = "application/zip";
          fg = c.bright_red;
        }
        {
          mime = "application/gzip";
          fg = c.bright_red;
        }
        {
          mime = "application/x-tar";
          fg = c.bright_red;
        }
        {
          mime = "application/x-7z-compressed";
          fg = c.bright_red;
        }
        {
          mime = "application/x-rar";
          fg = c.bright_red;
        }
      ];
    };

    plugins = with pkgs.yaziPlugins; {
      git = {
        package = git;
        setup = true;
        settings.order = 1500;
      };
      full-border = {
        package = full-border;
        setup = true;
      };
      smart-filter = {
        package = smart-filter;
        setup = true;
      };
      inherit
        jump-to-char
        toggle-pane
        zoom
        ;
    };

    keymap.mgr.prepend_keymap = [
      {
        on = "=";
        run = "plugin zoom 1";
        desc = "Zoom in the preview";
      }
      {
        on = "-";
        run = "plugin zoom -1";
        desc = "Zoom out the preview";
      }
      {
        on = "T";
        run = "plugin toggle-pane max-preview";
        desc = "Maximize or restore the preview";
      }
      {
        on = "F";
        run = "plugin jump-to-char";
        desc = "Jump to the next file starting with a character";
      }
      {
        on = [
          "f"
          "F"
        ];
        run = "plugin smart-filter";
        desc = "Smart filter the current directory";
      }
      {
        on = "K";
        run = "arrow -50%";
        desc = "Move cursor up half page";
      }
      {
        on = "J";
        run = "arrow 50%";
        desc = "Move cursor down half page";
      }
      {
        on = "S";
        run = "search fd";
        desc = "Search files by name using fd";
      }
      {
        on = "<C-s>";
        run = "shell \"$SHELL\" --block --confirm";
        desc = "Open a shell here";
      }
    ];
  };

  programs.btop = {
    enable = true;
    settings = {
      color_theme = "gruvbox_material_dark";
      vim_keys = true;
    };
  };

  programs.lazygit = let
    gl = (import ../../../lib/gruvbox.nix).raw;
    H = v: "#${v}";
  in {
    enable = true;
    settings = {
      gui = {
        theme = {
          activeBorderColor = [(H gl.bright_orange) "bold"];
          inactiveBorderColor = [(H gl.gray)];
          searchingActiveBorderColor = [(H gl.bright_orange) "bold"];
          optionsTextColor = [(H gl.bright_blue)];
          selectedLineBgColor = [(H gl.bg1)];
          cherryPickedCommitFgColor = [(H gl.bright_blue)];
          cherryPickedCommitBgColor = [(H gl.red)];
          markedBaseCommitFgColor = [(H gl.bright_blue)];
          markedBaseCommitBgColor = [(H gl.yellow)];
          unstagedChangesColor = [(H gl.red)];
          defaultFgColor = [(H gl.fg)];
        };
      };
    };
  };
}
