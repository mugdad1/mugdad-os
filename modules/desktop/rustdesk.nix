{
  pkgs,
  ...
}: {
  # Remote control from the phone — his ask 2026-11-29: "i want to control the
  # mouse of victus" → KDE Connect was tried and rejected the same day
  # ("rm this bring rustdesk"). RustDesk is a full remote desktop: the phone
  # sees the screen and drives the pointer, instead of a blind touchpad.
  # Both laptops get it; "why it isnt in t480" was his question when it was
  # victus-only for one generation.
  #
  # The client only talks outbound to the public rendezvous server and hole
  # punches / relays, so no inbound port has to be opened. The system service
  # is what makes the machine reachable with nobody logged in; the GUI
  # (`rustdesk`, from the menu) is where the ID and the permanent password
  # live, and it also runs in the tray for the current session.
  environment.systemPackages = [pkgs.rustdesk];

  systemd.services.rustdesk = {
    description = "RustDesk remote desktop service";
    after = ["network.target"];
    wantedBy = ["multi-user.target"];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.rustdesk}/bin/rustdesk --service";
      Restart = "always";
      RestartSec = 3;
    };
  };
}
