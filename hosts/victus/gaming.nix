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
  ];
}
