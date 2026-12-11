# oldpc — Core 2 Duo E7500 (Wolfdale), 4 GB DDR2-1066 (up from 1x2 GB on
# 2026-12-11), Intel iGPU, Legacy BIOS.
# Started as a deliberately lean Cinnamon box; on 2026-12-11 he asked for
# Hyprland "with my config" and the fish setup. That means the gruvbox desktop
# stack, not the laptops' full app suite: the desktop modules are imported
# individually below and variables.nix lists the exact home modules, so Zen,
# the flatpak apps, vscodium and the rest never land here. Cinnamon stays as
# the X11 session next to Hyprland, the safer choice on this GPU.
{
  lib,
  pkgs,
  variables,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ../../modules/core
    # Individually rather than ../../modules/desktop, whose directory import
    # also brings the flatpak app suite, artcraft and localsend.
    ../../modules/desktop/fonts.nix
    ../../modules/desktop/hyprland.nix
    ../../modules/desktop/pipewire.nix
    ../../modules/desktop/printing.nix
    ../../modules/desktop/services.nix
    ../../modules/desktop/sessions.nix
    ../../modules/desktop/wayland.nix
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
  # greetd from modules/desktop/sessions.nix is the display manager, so no
  # LightDM here; Cinnamon and Hyprland are both offered as sessions.
  services.xserver = {
    enable = true;
    videoDrivers = ["modesetting"];
    xkb = {
      layout = variables.keyboardLayout or "us";
      options = variables.keyboardOptions or "";
    };
  };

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
    chromium # the only browser on this box
    gnome-terminal
    xed # simple text editor
    evince # PDF viewer (documents / print preview)
    file-roller
    gnome-calculator
    htop

    # ArtCraft office suite, installed natively instead of through flatpak:
    # a flatpak runtime is several hundred MB resident, which this box cannot
    # spare even at 4 GB. The other hosts use the flatpak launcher.
    wordcraft # DOCX/ODT/RTF word processor
    deckcraft # PPTX presentations

    # Same HP setup as the other hosts (P1102 host-based plugin). printing.nix
    # already registers hplipWithPlugin as a CUPS driver; adding it to the
    # system profile puts hp-setup/hp-info/hp-plugin on PATH too.
    hplipWithPlugin
  ];

  # modules/home/apps/xdg.nix is not imported on this box, so the web handling
  # stays local: Chromium for HTML, the native ArtCraft pair for documents.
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
