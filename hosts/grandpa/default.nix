# grandpa — headless server: Intel i3-2120, 6 GiB RAM, one 1 TB HDD, no
# discrete GPU. Imports modules/core plus host-local siblings; never
# modules/desktop.
{
  username,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ../../modules/core
    # A directory module loads its default.nix only, so every sibling below
    # must be listed explicitly.
    ./packages.nix
    ./overrides.nix
    ./services.nix
  ];

  boot.loader.efi.efiSysMountPoint = "/boot";

  # Headless: the only way in is SSH. These keys belong to t480s and victus;
  # the installed system has no password for ${username} yet, so key login is
  # the bootstrap path.
  users.users.${username}.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGqKVCK8tsd5zNpz0YXnJlElFsoyPi7ULK0S+uU/HX5L"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILzZA07M7ZDGyfoCNOofI4uPwRS5s2VGgs8+gnqqtSzx"
  ];

  # Literal-IP NTP so the clock can be fixed even when DNS is down.
  services.timesyncd.enable = true;
  networking.timeServers = [
    "162.159.200.1" # time.cloudflare.com
    "216.239.35.0" # time.google.com
    "216.239.35.4"
  ];

  # Slow spinning disk and 6 GiB RAM: compressed RAM swap beats a swap file.
  zramSwap = {
    enable = true;
    algorithm = "lz4";
    memoryPercent = 35;
    priority = 100;
  };

  # Forgejo, gitea-mirror and SearXNG moved to asus on 2026-11-18. Their data
  # was moved with them; no port or unit for them remains on this host.

  # Seafile, Invidious and the service index moved to asus on 2026-12-03
  # (this box off for the time being). No compose project and no nginx remain
  # here; the container volumes are still on this host's disk, untouched.
}
