# Dell Precision Tower 3420 — Kaby Lake i5-7400, Intel HD 630, 16 GB DDR4-2133,
# SATA SSD, UEFI. Same desktop stack as the laptops (Cinnamon + Hyprland),
# with the ArtCraft suite from flatpak, VLC, and the iGPU driving two outputs:
# DisplayPort -> HDMI -> main monitor, HDMI -> projector. The HD 630 is Gen9.5,
# so Hyprland runs on it next to Cinnamon's X11 session.
{
  lib,
  pkgs,
  variables,
  ...
}: let
  # Cinnamon only: the session wrapper exports Arabic while Hyprland keeps
  # the fleet's default en_US locale. Keeping the wrapper's basename matching
  # the real session binary preserves sessions.nix's XDG_CURRENT_DESKTOP case.
  cinnamonArabic = pkgs.writeShellScriptBin "cinnamon-session-cinnamon" ''
    export LANG=ar_SA.UTF-8
    export LANGUAGE=ar_SA:en_US
    exec ${pkgs.cinnamon}/bin/cinnamon-session-cinnamon "$@"
  '';
in {
  imports = [
    ./hardware-configuration.nix
    ../../modules/core
    ../../modules/desktop
  ];

  # Kaby Lake iGPU (HD 630, Gen9.5): modesetting + mesa, and iHD for VA-API so
  # video decoding works on both the monitor and the projector.
  hardware.graphics.extraPackages = with pkgs; [
    intel-media-driver
  ];
  environment.sessionVariables.LIBVA_DRIVER_NAME = "iHD";

  services.xserver = {
    enable = true;
    videoDrivers = ["modesetting"];
    xkb = {
      layout = variables.keyboardLayout or "us";
      options = variables.keyboardOptions or "";
    };
  };

  # Arabic desktop for Cinnamon only: menus, dates and numbers come up in
  # Arabic with English as the gettext fallback, while Hyprland stays on the
  # fleet's en_US locale. ar_SA is still generated into the locale archive; the
  # Cinnamon session entries below export LANG/LANGUAGE for that session alone.
  # The Arabic faces (kacst sans, Amiri Naskh, Scheherazade) come from
  # modules/desktop/fonts.nix, imported above.
  i18n.supportedLocales = [
    "ar_SA.UTF-8/UTF-8"
    "en_US.UTF-8/UTF-8"
    "C.UTF-8/UTF-8"
  ];

  # Override the shared sessions.nix entries so only the two Cinnamon sessions
  # run through the Arabic wrapper; Hyprland keeps its normal desktop entry.
  environment.etc = {
    "wayland-sessions/cinnamon.desktop".text = lib.mkForce ''
      [Desktop Entry]
      Name=Cinnamon on Wayland (Experimental)
      Comment=Cinnamon desktop environment on Wayland
      Exec=${cinnamonArabic}/bin/cinnamon-session-cinnamon --wayland
      Type=Application
      DesktopNames=X-Cinnamon
      Keywords=desktop;cinnamon;wayland;
    '';

    "xsessions/cinnamon.desktop".text = lib.mkForce ''
      [Desktop Entry]
      Name=Cinnamon
      Comment=Cinnamon desktop environment on X11
      Exec=${cinnamonArabic}/bin/cinnamon-session-cinnamon
      Type=Application
      DesktopNames=X-Cinnamon
      Keywords=desktop;cinnamon;x11;
    '';
  };

  services.gvfs.enable = true;
  services.udisks2.enable = true;
  services.upower.enable = true;

  environment.systemPackages = with pkgs; [
    chromium # default browser; Zen is installed via home-manager as an alternative
    xed-editor # simple text editor (Linux Mint Xed, not Intel XED)
    evince # PDF viewer (documents / print preview)
    file-roller
    gnome-calculator
    vlc # media player, owns the audio/video handlers below
    pavucontrol # GUI sound settings (Waybar's right-click target)

    # The script dependencies that used to arrive with modules/home/apps/gui.nix,
    # without pulling in GIMP/OBS/kdenlive etc.
    imv # default image viewer (imv-dir.desktop)
    grim
    slurp
    maim
    slop
    xclip
    wlsunset # toggle-nightlight.sh
    freetube # web-search.sh's YouTube option

    htop
    btop

    ## Office / Productivity
    libreoffice-stable

    # LocalSend, same zlib wrapper fix the laptops use in apps/gui.nix.
    # nixpkgs c555305 turned extraWrapProgramArgs into a list of args.
    (localsend.overrideAttrs (old: {
      extraWrapProgramArgs =
        (old.extraWrapProgramArgs or [])
        ++ [
          "--prefix"
          "LD_LIBRARY_PATH"
          ":"
          "${zlib}/lib"
        ];
    }))

    # Same HP setup as the other hosts (P1102 host-based plugin). printing.nix
    # already registers hplipWithPlugin as a CUPS driver; adding it to the
    # system profile puts hp-setup/hp-info/hp-plugin on PATH too.
    hplipWithPlugin
  ];

  # modules/home/apps/xdg.nix is not imported on this host, so the web and
  # document handling stays local: Chromium for HTML (Zen is installed but not
  # the default), the ArtCraft flatpaks for Word/PowerPoint files, imv for
  # images, and VLC for all audio and video (never SoundCraft).
  xdg.mime.defaultApplications = {
    "text/html" = ["chromium.desktop"];
    "application/xhtml+xml" = ["chromium.desktop"];
    "x-scheme-handler/http" = ["chromium.desktop"];
    "x-scheme-handler/https" = ["chromium.desktop"];
    "x-scheme-handler/about" = ["chromium.desktop"];
    "x-scheme-handler/unknown" = ["chromium.desktop"];

    "application/msword" = ["ai.storyteller.wordcraft.desktop"];
    "application/rtf" = ["ai.storyteller.wordcraft.desktop"];
    "text/rtf" = ["ai.storyteller.wordcraft.desktop"];
    "application/vnd.oasis.opendocument.text" = ["ai.storyteller.wordcraft.desktop"];
    "application/vnd.openxmlformats-officedocument.wordprocessingml.document" = [
      "ai.storyteller.wordcraft.desktop"
    ];

    "application/vnd.oasis.opendocument.presentation" = ["ai.storyteller.deckcraft.desktop"];
    "application/vnd.openxmlformats-officedocument.presentationml.presentation" = [
      "ai.storyteller.deckcraft.desktop"
    ];

    # imv opens images, VLC owns every audio/video type on this host.
    "image/bmp" = ["imv-dir.desktop"];
    "image/gif" = ["imv-dir.desktop"];
    "image/jpeg" = ["imv-dir.desktop"];
    "image/jpg" = ["imv-dir.desktop"];
    "image/png" = ["imv-dir.desktop"];
    "image/svg+xml" = ["imv-dir.desktop"];
    "image/tiff" = ["imv-dir.desktop"];
    "image/vnd.microsoft.icon" = ["imv-dir.desktop"];
    "image/webp" = ["imv-dir.desktop"];

    "audio/aac" = ["vlc.desktop"];
    "audio/mpeg" = ["vlc.desktop"];
    "audio/ogg" = ["vlc.desktop"];
    "audio/opus" = ["vlc.desktop"];
    "audio/wav" = ["vlc.desktop"];
    "audio/webm" = ["vlc.desktop"];
    "audio/x-matroska" = ["vlc.desktop"];

    "video/mp2t" = ["vlc.desktop"];
    "video/mp4" = ["vlc.desktop"];
    "video/mpeg" = ["vlc.desktop"];
    "video/ogg" = ["vlc.desktop"];
    "video/webm" = ["vlc.desktop"];
    "video/x-flv" = ["vlc.desktop"];
    "video/x-matroska" = ["vlc.desktop"];
    "video/x-msvideo" = ["vlc.desktop"];
  };

  environment.sessionVariables.BROWSER = "chromium";

  # Admin path from the laptops, same keys grandpa carries.
  users.users.${variables.username}.openssh.authorizedKeys.keys = [
    # t480s
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGqKVCK8tsd5zNpz0YXnJlElFsoyPi7ULK0S+uU/HX5L"
    # victus
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILzZA07M7ZDGyfoCNOofI4uPwRS5s2VGgs8+gnqqtSzx"
  ];
}
