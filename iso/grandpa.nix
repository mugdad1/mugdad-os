# Headless installer ISO for grandpa: sshd comes up on the wired LAN with the
# t480s key already trusted, so the box can be installed without ever attaching
# a screen. `nixos` also gets a known fallback password; change it (or drop it)
# once the real system is installed. Tailscale is deliberately left out — join
# the tailnet by hand after the first LAN login.
{
  modulesPath,
  lib,
  ...
}: {
  imports = [
    (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix")
  ];

  networking.hostName = "grandpa-installer";

  services.openssh = {
    enable = true;
    openFirewall = true;
    settings = {
      PasswordAuthentication = true;
      PermitRootLogin = "yes";
    };
  };

  # The live profile gives nixos/root empty passwords, which sshd refuses.
  # The key makes t480s passwordless; the password is the fallback.
  users.users.nixos = {
    initialPassword = lib.mkForce "grandpa";
    initialHashedPassword = lib.mkForce null;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGqKVCK8tsd5zNpz0YXnJlElFsoyPi7ULK0S+uU/HX5L"
    ];
  };

  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGqKVCK8tsd5zNpz0YXnJlElFsoyPi7ULK0S+uU/HX5L"
  ];

  # Nothing graphical is available on this box; boot straight to the console.
  systemd.defaultUnit = "multi-user.target";
}
