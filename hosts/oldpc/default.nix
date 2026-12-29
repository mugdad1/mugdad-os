# oldpc — Core 2 Duo E7500 (Wolfdale), 4 GB DDR2-1066 (up from 1x2 GB on
# 2026-12-11), Intel iGPU, Legacy BIOS.
# Deliberately lean: Cinnamon only (no Hyprland, Flatpak or Linux Mint app
# suite) and a minimal home-manager tree (git only), because there is no room
# for the full desktop stack.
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
    ../../modules/desktop/printing.nix
    ../../modules/hardware/aic8800dc.nix
  ];

  # modules/core/boot.nix enables systemd-boot, which needs UEFI. This box is
  # Legacy BIOS, so use GRUB on the MBR instead. Point `device` at the real
  # disk when installing.
  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
  boot.loader.grub = {
    enable = true;
    device = "/dev/sda";
    useOSProber = false;
    configurationLimit = 10;
  };

  # Stable LTS kernel rather than the fleet's _latest: safest on 2008-era hw.
  boot.kernelPackages = lib.mkForce pkgs.linuxPackages;

  # Old Intel iGPU (Core 2 era): the in-kernel modesetting driver plus mesa.
  # No proprietary driver, and no intel-media-driver (that needs Gen8+).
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

  # Straight into Cinnamon on power-up: this box is a single-user desktop with
  # no secrets on it, so the greeter is only a step to click through.
  services.displayManager.autoLogin = {
    enable = true;
    user = variables.username;
  };

  # Arabic desktop: menus, dates and numbers come up in Arabic, with English
  # Arabic faces for the UI and documents (kacst sans, Amiri Naskh,
  # Scheherazade) come from the full fleet font set in
  # modules/desktop/fonts.nix, imported above.
  i18n.defaultLocale = "ar_SA.UTF-8";
  i18n.supportedLocales = [
    "ar_SA.UTF-8/UTF-8"
    "en_US.UTF-8/UTF-8"
    "C.UTF-8/UTF-8"
  ];

  # LightDM starts the session from systemd's empty environment, so it never
  # reads /etc/locale.conf and Cinnamon would come up English while the console
  # is Arabic. Export the locale in the session script instead.
  services.xserver.displayManager.sessionCommands = ''
    export LANG=ar_SA.UTF-8
    export LANGUAGE=ar_SA:en_US
  '';

  # Skip the full Linux Mint app suite (pix, xviewer, celluloid, warpinator, …);
  # only what "basics" means for this machine is installed below.
  services.cinnamon.apps.enable = false;

  # No Bluetooth on this box: disable the stack and keep blueman out of the
  # menu.
  hardware.bluetooth.enable = lib.mkForce false;
  environment.cinnamon.excludePackages = [pkgs.blueman];

  services.gvfs.enable = true;
  services.udisks2.enable = true;
  services.upower.enable = true;

  # Wi-Fi is a USB 802.11n dongle (AIC8800DC, see hardware.aic8800dc below).
  # wpa_supplicant is the forgiving backend for old/odd Realtek/MediaTek
  # drivers, so use it here instead of the fleet's iwd, and pull every firmware
  # blob so the adapter's firmware is present.
  networking.networkmanager.wifi.backend = lib.mkForce "wpa_supplicant";
  networking.wireless.iwd.enable = lib.mkForce false;
  hardware.enableAllFirmware = true;

  # The Tenda/AIC8800DC stick ships as a mass-storage driver CD; this builds
  # the out-of-tree module and flips it into Wi-Fi mode with udev.
  hardware.aic8800dc.enable = true;

  # 4 GB RAM: compressed swap in RAM is still the swap, since the disk is an
  # old spindle. 50% (2 GB of zram) is enough headroom now that the box has
  # twice the memory it was designed for; 100% was the 2 GB workaround.
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
  };

  systemd.oomd.enable = true;

  environment.systemPackages = with pkgs; [
    chromium # the only browser, per request
    gnome-terminal
    xed-editor # simple text editor (Linux Mint Xed, not Intel XED)
    evince # PDF viewer (documents / print preview)
    file-roller
    gnome-calculator
    htop
    imv # default image viewer (imv-dir.desktop)
    vlc # media player; default for the audio/video handlers below

    # ArtCraft office suite: only the word processor and presentations app,
    # installed natively from nixpkgs instead of flatpak (a flatpak runtime is
    # several hundred MB resident on a 2 GB box). The other hosts still use the
    # flatpak launcher for the rest of the suite.
    wordcraft # DOCX/ODT/RTF word processor
    deckcraft # PPTX presentations

    # Same HP setup as the other hosts (P1102 host-based plugin). printing.nix
    # already registers hplipWithPlugin as a CUPS driver; adding it to the
    # system profile puts hp-setup/hp-info/hp-plugin on PATH too.
    hplipWithPlugin
  ];

  # Chromium is the web handler; this host does not import the home xdg stack.
  # Documents open in the native ArtCraft apps instead of a flatpak office suite;
  # imv handles images and VLC owns all audio and video.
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

  # Admin path from the laptops, same keys grandpa carries: the box sits in a
  # corner without a screen and is driven over SSH most of the time.
  users.users.${variables.username}.openssh.authorizedKeys.keys = [
    # t480s
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGqKVCK8tsd5zNpz0YXnJlElFsoyPi7ULK0S+uU/HX5L"
    # victus
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILzZA07M7ZDGyfoCNOofI4uPwRS5s2VGgs8+gnqqtSzx"
  ];
}
