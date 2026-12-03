_: {
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  hardware.enableRedistributableFirmware = true;

  services.udev.extraRules = ''
    # Disable USB autosuspend to prevent ADB disconnections.
    ACTION=="add", SUBSYSTEM=="usb", ATTR{power/control}="on"

    # Hide the WD My Passport "Virtual CD" (SmartWare/Unlocker emulation) that
    # the 1058:070a USB bridge exposes as a read-only CD drive. It is firmware,
    # not a partition, so it cannot be deleted; UDISKS_IGNORE keeps udisks and
    # file managers from showing it every time the enclosure is plugged in.
    ACTION=="add|change", SUBSYSTEM=="block", ENV{ID_CDROM}=="1", ATTRS{idVendor}=="1058", ATTRS{idProduct}=="070a", ENV{UDISKS_IGNORE}="1"

    # Hide V4L2 metadata-only nodes (no capture capability) from user-session
    # apps. Some webcams expose an extra /dev/video* node that browsers/Meet can
    # pick, resulting in camera permission granted but no video preview.
    SUBSYSTEM=="video4linux", ENV{ID_V4L_CAPABILITIES}!="*:capture:*", TAG-="uaccess", TAG-="seat", MODE="0600", GROUP="root"
  '';
}
