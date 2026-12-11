# Minimal (text) installer ISO for oldpc. It was written when the box had
# 2 GB RAM, which the graphical ISO refuses to run in; the box now has 4 GB
# (2026-12-11) and can use the stock graphical ISO, so this stays as the
# console/headless option. It carries the AIC8800DC USB Wi-Fi driver (the
# Tenda dongle) and the t480s SSH key, so it installs over Wi-Fi or headless.
{
  modulesPath,
  lib,
  ...
}: {
  imports = [
    (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix")
    ../modules/hardware/aic8800dc.nix
  ];

  networking.hostName = "oldpc-installer";

  hardware.aic8800dc.enable = true;

  services.openssh = {
    enable = true;
    openFirewall = true;
    settings = {
      PasswordAuthentication = true;
      PermitRootLogin = "yes";
    };
  };

  # The live profile gives nixos/root empty passwords, which sshd refuses.
  users.users.nixos = {
    initialPassword = lib.mkForce "oldpc";
    initialHashedPassword = lib.mkForce null;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGqKVCK8tsd5zNpz0YXnJlElFsoyPi7ULK0S+uU/HX5L"
    ];
  };

  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGqKVCK8tsd5zNpz0YXnJlElFsoyPi7ULK0S+uU/HX5L"
  ];

  systemd.defaultUnit = "multi-user.target";
}
