# Dell Precision Tower 3420 — Kaby Lake i5-7400, Intel HD 630, 16 GB DDR4-2133,
# SATA SSD, UEFI. Same small desktop as oldpc (Cinnamon, the basic app set,
# no Hyprland), but with the ArtCraft suite from flatpak, VLC, and the iGPU
# driving two outputs: DisplayPort -> HDMI -> main monitor, HDMI -> projector.
{
  lib,
  pkgs,
  variables,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ../../modules/core
    ../../modules/desktop/fonts.nix
    ../../modules/desktop/pipewire.nix
    ../../modules/desktop/printing.nix
    ../../modules/desktop/flatpak.nix
    ../../modules/desktop/artcraft.nix
    ../../modules/desktop/localsend.nix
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
    displayManager.lightdm.enable = true;
    xkb = {
      layout = variables.keyboardLayout or "us";
      options = variables.keyboardOptions or "";
    };
  };

  # Moved out of xserver in 27.05.
  services.desktopManager.cinnamon.enable = true;

  # Only what "basics" means for this machine; the Mint app suite is clutter.
  services.cinnamon.apps.enable = false;

  services.gvfs.enable = true;
  services.udisks2.enable = true;
  services.upower.enable = true;

  environment.systemPackages = with pkgs; [
    chromium # the only browser, same as oldpc
    gnome-terminal
    xed-editor # simple text editor (Linux Mint Xed, not Intel XED)
    evince # PDF viewer (documents / print preview)
    file-roller
    gnome-calculator
    vlc # media player, own the video handlers below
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

  # Word and presentation files open in the ArtCraft apps, which this host
  # installs from the suite's flatpak remote (modules/desktop/artcraft.nix), so
  # the native wordcraft/deckcraft are not duplicated here. Everything else
  # goes to Chromium, video to VLC.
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

    "video/mp4" = ["vlc.desktop"];
    "video/x-matroska" = ["vlc.desktop"];
    "video/webm" = ["vlc.desktop"];
    "video/x-msvideo" = ["vlc.desktop"];
    "video/mpeg" = ["vlc.desktop"];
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
