{
  config,
  lib,
  pkgs,
  host,
  ...
}: let
  # When Blocky is on it owns :53, so resolved and resolvconf get out of the way.
  localDns = config.services.blocky.enable;
  laptop = host == "victus" || host == "t480s";
  # asus is headless, but Wi-Fi is its only uplink, so it needs the same
  # NetworkManager + iwd stack as the laptops — just without the applet.
  # oldpc is a legacy desktop (Core 2 Duo, 4 GB): it needs NetworkManager for
  # wired and/or Wi-Fi; no laptop-only tweaks.
  wifiHost = laptop || host == "asus" || host == "oldpc";
in {
  networking = {
    hostName = host;
    enableIPv6 = false;

    # grandpa is the only wired-only host.
    networkmanager = lib.mkIf wifiHost {
      enable = true;
      wifi.backend = "iwd";
      wifi.powersave = false;
      dns = lib.mkIf localDns "none";

      # With the iwd backend NetworkManager does not reliably re-apply its own
      # powersave setting, and rtw88 drops the link when the radio sleeps.
      dispatcherScripts = lib.mkIf wifiHost [
        {
          type = "basic";
          source = pkgs.writeText "wifi-powersave-off" ''
            #!/bin/sh
            [ "$1" = "wlan0" ] || exit 0
            ${pkgs.iw}/bin/iw dev wlan0 set power_save off
          '';
        }
      ];
    };

    # Ports are opened by the module that needs them, never centrally.
    firewall.enable = true;
  };

  networking.wireless.iwd.enable = lib.mkIf wifiHost true;

  services.resolved = lib.mkIf (!localDns) {
    enable = true;
    settings.Resolve = {
      DNSSEC = "allow-downgrade";
      Domains = ["~."];
      FallbackDNS = [
        "9.9.9.9"
        "149.112.112.112"
      ];
    };
  };

  networking.resolvconf.enable = lib.mkIf localDns false;
  environment.etc."resolv.conf".text = lib.mkIf localDns ''
    nameserver 127.0.0.1
    options edns0
  '';

  environment.systemPackages = with pkgs;
    # oldpc's only uplink is the USB Wi-Fi dongle, so it gets the panel applet
    # too: without it the first join means typing nmcli into a terminal.
    lib.optionals (laptop || host == "oldpc") [networkmanagerapplet]
    ++ lib.optionals wifiHost [iw];
}
