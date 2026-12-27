{pkgs, ...}: {
  documentation.nixos.enable = false;
  # python3.14's doc build is currently broken in nixpkgs (sphinx
  # search_scorer.js missing); keep man/info but skip all "doc" outputs.
  documentation.doc.enable = false;

  programs = {
    dconf.enable = true;
    fish.enable = true;

    gnupg.agent = {
      enable = true;
      enableSSHSupport = false;
    };

    appimage.enable = true;

    # lets Mason-installed (dynamically linked) LSP servers/tools run
    nix-ld.enable = true;

    java = {
      enable = true;
      package = pkgs.jdk21;
    };
  };

  environment.systemPackages = with pkgs; [
    # LaTeX toolchain for reports and slides: pdflatex, latexmk, IEEEtran.
    # texlive.combine is removed in 27.05; texliveMedium.withPackages is the
    # supported spelling (the "medium" scheme matches what we had).
    (texliveMedium.withPackages (ps:
      with ps; [
        ieeetran
        booktabs
        latexmk
      ]))

    # Every host gets opencode from here; grandpa imports no home-manager stack.
    opencode

    # mcli rebuilds any host from any other host, so the tool itself is core:
    # servers had it via server-packages and desktops via scripts/default.nix,
    # but a lean host like oldpc/tower got neither.
    (writeShellScriptBin "mcli" (builtins.readFile ../../scripts/mcli.sh))

    # Every host must be able to run Python scripts, headless ones included
    # (the desktop home tree is not imported on asus or grandpa).
    python3

    # `ac` — one command for the AC, straight to the ESP8266's web server.
    # No Home Assistant in the path. It lives in core so every host has it
    # (headless servers included), independent of the home-manager tree.
    (writeShellApplication {
      name = "ac";
      runtimeInputs = [curl python3];
      text = builtins.readFile ../../scripts/ac.sh;
    })
    cachix
    nftables # `sudo nft list ruleset` — the firewall is nftables

    # adb / fastboot for his phone. androidSdk/flutter were dropped 2026-10-13.
    android-tools
    usbutils

    # Hardware identification — every host must be able to describe itself.
    pciutils
    dmidecode
    fastfetch
    hwinfo
    lshw
    smartmontools
    nvme-cli
    ethtool
    lm_sensors

    aria2
    lz4
    ninja
    pkg-config
    libusb1
    cryptopp
    poppler-utils
    tesseract
    imagemagick
    antiword
    pdftk
    qpdf
    ghostscript
    trash-cli
    onefetch
  ];
}
