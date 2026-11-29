{
  pkgs,
  ...
}: {
  # Phone as a touchpad/keyboard for the laptop — his ask 2026-11-29:
  # "i want to control the mouse of victus" / "but i removed the touchpad".
  #
  # The Android app (KDE Connect, on F-Droid) talks to `kdeconnectd` over
  # TCP/UDP 1714-1764; the module opens exactly those ports and turns on
  # `hardware.uinput` for the digitizer plugin. On Cinnamon/X11 the remote
  # pointer goes through XTest; a Wayland session needs the input portal.
  #
  # Pair from the laptop (`kdeconnect-cli -l`, then `--pair -d <id>`): the
  # request shows up on the phone, which is the side that has a UI here —
  # Cinnamon has no KDE tray indicator to answer a phone-initiated request.
  programs.kdeconnect.enable = true;

  # The module only installs the binaries; nothing starts the daemon at login,
  # and a phone-initiated pair request is a UDP packet rather than a D-Bus
  # call, so D-Bus activation never fires on its own. The session starts it.
  environment.etc."xdg/autostart/kdeconnectd.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=KDE Connect
    Exec=${pkgs.kdePackages.kdeconnect-kde}/bin/kdeconnectd
    NoDisplay=true
    X-GNOME-Autostart-enabled=true
  '';
}
