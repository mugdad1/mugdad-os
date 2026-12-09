# ThinkPad T480s — Intel iGPU only, desktop enabled.
{
  pkgs,
  inputs,
  ...
}: {
  imports = [
    inputs.nixos-hardware.nixosModules.lenovo-thinkpad-t480s
    ./hardware-configuration.nix
    ./gaming.nix
    ../../modules/waydroid.nix
    ../../modules/core
    ../../modules/desktop
    ../../modules/hardware/aic8800dc.nix
  ];

  # AIC8800DC USB Wi-Fi dongle (Tenda W311MI v6.0): used to test the same
  # stick oldpc will install with, and as a fallback adapter.
  hardware.aic8800dc.enable = true;

  hardware.graphics = {
    extraPackages = with pkgs; [
      intel-media-driver
      intel-compute-runtime
    ];
  };

  boot.kernelParams = [
    "mem_sleep_default=deep"
    "psmouse.synaptics_intertouch=1"
    "nowatchdog"
    "psi=1"
    "rootflags=noatime"
    "fbcon=nodefer"
  ];

  # The T480 has a documented EC power-limit bug that drops the CPU to
  # ~400 MHz; throttled writes the MSRs and coexists with PPD. TLP stays off.
  services.throttled.enable = true;
  services.tlp.enable = false;
  services.power-profiles-daemon.enable = true;

  environment.systemPackages = [
    pkgs.powertop
    pkgs.tmux
  ];

  systemd.services.battery-threshold = {
    description = "Set battery charge threshold";
    after = ["multi-user.target"];
    wantedBy = ["multi-user.target"];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.bash}/bin/bash -c 'for bat in /sys/class/power_supply/BAT*; do [ -f \"$bat/charge_control_end_threshold\" ] && echo 85 > \"$bat/charge_control_end_threshold\"; done'";
      ProtectSystem = "strict";
      PrivateTmp = true;
      NoNewPrivileges = true;
      RestrictSUIDSGID = true;
    };
  };

  services.logind.settings.Login = {
    HandleLidSwitch = "ignore";
    HandleLidSwitchExternalPower = "ignore";
    HandleLidSwitchDocked = "ignore";
  };

  environment.etc."libinput/local-overrides.quirks".text = ''
    [Trackpoint Buttons Only]
    MatchName=*Elan TrackPoint*
    AttrEventCode=-REL_X;-REL_Y
  '';

  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "iHD";
  };
}
