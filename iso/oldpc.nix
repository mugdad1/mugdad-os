# Minimal (text) installer ISO for oldpc. The box has only 2 GB RAM, which the
# graphical ISO refuses to run in, so this is the console installer. It carries
# the AIC8800DC USB Wi-Fi driver (the Tenda dongle) and the t480s SSH key, so
# the machine can be installed over Wi-Fi or driven headless from t480s.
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
