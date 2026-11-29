{
  # The phone as a touchpad/keyboard for the laptop — his ask 2026-11-29:
  # "i want to control the mouse of victus" / "but i removed the touchpad".
  #
  # The Android app (KDE Connect, on F-Droid) talks to `kdeconnectd` over
  # TCP/UDP 1714-1764; the module opens exactly those ports and turns on
  # `hardware.uinput` for the digitizer plugin. On Cinnamon/X11 the remote
  # pointer goes through XTest, so nothing else is needed; a Wayland session
  # needs the input portal instead.
  #
  # Pairing is done from the laptop (`kdeconnect-cli -l`, then
  # `--pair -d <id>`): the request pops up on the phone, which is the half
  # that has a UI on a Cinnamon desktop with no KDE tray indicator.
  programs.kdeconnect.enable = true;
}
