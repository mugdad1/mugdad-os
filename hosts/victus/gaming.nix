{pkgs, ...}: let
  # TLauncher ships its own JRE 21 in ~/.tlauncher and dlopen()s GTK3, X11 and
  # audio libraries from the usual Linux paths. nix-ld is enabled in
  # modules/core; extend its library set on this host only so the bundled JRE
  # (and the LWJGL natives Minecraft downloads) resolve them without an
  # LD_LIBRARY_PATH wrapper.
  tlauncher = pkgs.writeShellApplication {
    name = "tlauncher";
    runtimeInputs = [pkgs.jdk8];
    text = ''
      # The nix-ld module exports this at login; keep a fallback so the
      # launcher also works from a session started before the switch.
      export NIX_LD_LIBRARY_PATH="''${NIX_LD_LIBRARY_PATH:-/run/current-system/sw/share/nix-ld/lib}"

      # NixOS keeps the GLX/EGL/Vulkan vendor libraries (Mesa on the iGPU,
      # NVIDIA on the dGPU) here; LWJGL dlopen()s them at game start.
      export LD_LIBRARY_PATH="/run/opengl-driver/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

      # Minecraft 26.3 bundles LWJGL with SDL 3.4.14, whose X11/XWayland
      # relative-mouse path is broken (SDL#16163, fixed in 3.4.18): the camera
      # stops as soon as the pointer reaches the edge of the screen. Preload
      # the fixed system SDL3 (3.4.20) so LWJGL's dlopen("libSDL3.so")
      # resolves to it instead of the bundled copy. Same fix as Mojira
      # MC-312114.
      export LD_PRELOAD="${pkgs.sdl3}/lib/libSDL3.so''${LD_PRELOAD:+:$LD_PRELOAD}"

      jar=""
      for candidate in "$HOME/Games/TLauncher.jar" \
                       "$HOME/Games/TLauncher/TLauncher.jar" \
                       "$HOME/Downloads/TLauncher.v18/TLauncher.jar"; do
        if [ -f "$candidate" ]; then
          jar="$candidate"
          break
        fi
      done
      if [ -z "$jar" ]; then
        echo "TLauncher.jar not found; put it in ~/Games/TLauncher/." >&2
        exit 1
      fi
      exec nvidia-offload java -Djava.net.preferIPv6Addresses=true -jar "$jar" "$@"
    '';
  };

  tlauncher-desktop = pkgs.makeDesktopItem {
    name = "tlauncher";
    desktopName = "TLauncher";
    comment = "Minecraft launcher (NVIDIA dGPU via PRIME offload)";
    exec = "tlauncher";
    icon = "applications-games";
    categories = ["Game"];
  };

  # BeamNG.drive 0.17.0.2 is a 2019 Windows-only build. DXVK 3.x crashes it on
  # startup with 0xC0000409 (STATUS_STACK_BUFFER_OVERRUN); 2.6.2 is the last
  # version that runs it. Wine's own vkd3d d3dcompiler_47 also fails to compile
  # deferred_decalV.hlsl (E5013: Invalid semantic 'SV_InstanceID'), so the
  # game's bundled Microsoft compiler is selected with d3dcompiler_47=n.
  dxvk262 = pkgs.stdenvNoCC.mkDerivation {
    pname = "dxvk";
    version = "2.6.2";
    src = pkgs.fetchurl {
      url = "https://github.com/doitsujin/dxvk/releases/download/v2.6.2/dxvk-2.6.2.tar.gz";
      hash = "sha256-F3YYdlVq/VVzbLiV0YT1ocVdQzUPGx47Ep+NKHBteZI=";
    };
    dontConfigure = true;
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -r x32 x64 "$out/"
      runHook postInstall
    '';
  };

  wineBeamng = pkgs.wineWow64Packages.stagingFull;

  beamng = pkgs.writeShellApplication {
    name = "beamng-0.17";
    runtimeInputs = [wineBeamng pkgs.gnused];
    text = ''
      export WINEPREFIX="$HOME/.local/share/wineprefixes/beamng"
      export WINEARCH=win64
      export WINEDEBUG=-all
      export WINEDLLOVERRIDES="''${WINEDLLOVERRIDES:+''${WINEDLLOVERRIDES},}d3dcompiler_47=n"

      # vsync=true selects DXVK's FIFO present mode and avoids black tearing.
      settings="$HOME/Documents/BeamNG.drive/settings/game-settings.ini"
      if [ -f "$settings" ]; then
        sed -i 's/^vsync = .*/vsync = true/' "$settings"
      fi

      exec nvidia-offload wine "$HOME/Games/BeamNG.drive.v0.17.0.2/BeamNG.drive.exe" "$@"
    '';
  };

  # The 2019 OceanofGames archive is not on a stable CDN: its direct link is
  # signed and expires (the pinned default is valid until 2027-01-27). When it
  # expires, get a fresh link from the game's page and set BEAMNG_URL.
  # SHA-256 pins the exact archive that was verified on the original install.
  beamng-zip-hash = "d6e98327c0b4da934a933f3d38d3a515b1fec7ed637cbe56e3409d689bfcadc9";

  beamng-download = pkgs.writeShellApplication {
    name = "beamng-0.17-download";
    runtimeInputs = [pkgs.curl pkgs.unzip pkgs.coreutils];
    text = ''
      set -euo pipefail
      game="$HOME/Games/BeamNG.drive.v0.17.0.2"
      zip="$HOME/Downloads/BeamNG_Drive_v0.17.0.2.zip"
      url="''${BEAMNG_URL:-https://195-201-8-50.top/Oceanofgames.com/BeamNG_Drive_v0.17.0.2.zip?md5=PANX7DJlll33htD0ELZdAQ&expires=1801052022}"

      if [ -f "$game/BeamNG.drive.exe" ]; then
        echo "BeamNG 0.17.0.2 already installed at $game"
        exit 0
      fi

      if [ ! -f "$zip" ]; then
        echo "Downloading BeamNG.drive 0.17.0.2 (5.7 GB)..."
        if ! curl -fL -C - -o "$zip" "$url"; then
          echo "Download failed — the signed link may have expired." >&2
          echo "Get a fresh link and run: BEAMNG_URL=<url> beamng-0.17-download" >&2
          exit 1
        fi
      fi

      actual=$(sha256sum "$zip" | cut -d' ' -f1)
      if [ "$actual" != "${beamng-zip-hash}" ]; then
        echo "SHA-256 mismatch: $actual (expected ${beamng-zip-hash})" >&2
        echo "Delete $zip, then set BEAMNG_URL to a fresh link and retry." >&2
        exit 1
      fi

      mkdir -p "$HOME/Games"
      unzip -q -o "$zip" -d "$HOME/Games"
      if [ ! -f "$game/BeamNG.drive.exe" ]; then
        echo "Expected $game/BeamNG.drive.exe after extraction" >&2
        exit 1
      fi
      echo "Installed to $game"
    '';
  };

  # One-time prefix setup. The VC++ and d3dx9 runtimes go in via winetricks,
  # then the pinned DXVK 2.6.2 DLLs replace whatever winetricks installed.
  beamng-setup = pkgs.writeShellApplication {
    name = "beamng-0.17-setup";
    runtimeInputs = [wineBeamng pkgs.winetricks pkgs.gnused beamng-download];
    text = ''
      set -euo pipefail
      beamng-0.17-download
      export WINEPREFIX="$HOME/.local/share/wineprefixes/beamng"
      export WINEARCH=win64
      export WINEDLLOVERRIDES="winemenubuilder.exe=d"
      mkdir -p "$WINEPREFIX"
      wineboot --init
      # vcrun2019 supersedes vcrun2017 and winetricks rejects having both.
      winetricks -q vcrun2019 ucrtbase2019 d3dx9

      for arch in x64 x32; do
        case "$arch" in
          x64) dir="$WINEPREFIX/drive_c/windows/system32" ;;
          x32) dir="$WINEPREFIX/drive_c/windows/syswow64" ;;
        esac
        for dll in d3d8 d3d9 d3d10 d3d10_1 d3d10core d3d11 dxgi; do
          if [ -f "${dxvk262}/$arch/$dll.dll" ]; then
            cp -f "${dxvk262}/$arch/$dll.dll" "$dir/$dll.dll"
          fi
        done
      done

      # vsync=true selects DXVK's FIFO present mode and avoids black tearing.
      settings="$HOME/Documents/BeamNG.drive/settings/game-settings.ini"
      if [ -f "$settings" ]; then
        sed -i 's/^vsync = .*/vsync = true/' "$settings"
      fi
      echo "BeamNG 0.17.0.2 prefix ready; run beamng-0.17."
    '';
  };

  beamng-desktop = pkgs.makeDesktopItem {
    name = "beamng-0.17";
    desktopName = "BeamNG.drive 0.17.0.2";
    comment = "BeamNG.drive 0.17.0.2 (Wine + DXVK 2.6.2, NVIDIA dGPU)";
    exec = "beamng-0.17";
    icon = "applications-games";
    categories = ["Game"];
  };
in {
  programs.nix-ld.libraries = with pkgs; [
    # AWT/Swing and the JavaFX glass backend.
    gtk3
    gdk-pixbuf
    pango
    atk
    cairo
    glib
    harfbuzz
    fribidi
    freetype
    fontconfig
    libxkbcommon

    # X11 / XWayland.
    libx11
    libxext
    libxrender
    libxi
    libxtst
    libxt
    libsm
    libice
    libxau
    libxdmcp
    libxfixes
    libxrandr
    libxcursor
    libxcomposite
    libxdamage
    libxscrnsaver
    libxcb

    # GPU / rendering.
    libGL
    libglvnd
    mesa
    vulkan-loader
    libgbm
    libdrm
    libxxf86vm
    libxinerama

    # Audio (JavaFX media, Minecraft sound).
    alsa-lib
    libpulseaudio

    # Loader/SSL odds and ends the bundled JRE expects.
    zlib
    nspr
    nss
    stdenv.cc.cc.lib
  ];

  environment.systemPackages = [
    tlauncher
    tlauncher-desktop
    dxvk262
    beamng-download
    beamng
    beamng-setup
    beamng-desktop
  ];
}
