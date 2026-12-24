# grandpa — headless server: Intel i3-2120, 6 GiB RAM, one 250 GB HDD (WD2500BEVS),
# no discrete GPU. Imports modules/core plus host-local siblings; never
# modules/desktop.
#
# This is the always-on web box: Seafile, SearXNG, study and the
# nginx index. Forgejo, gitea-mirror and Invidious left for asus on 2026-12-15
# (they are the random-I/O services; asus has the fleet's only SSD). Wired
# 1 GbE, ~5 GiB free RAM, and the data disk is now a 1 TB Seagate — but the
# system disk is still a 2008 5400 rpm WD, which is what the boot ordering
# below is about.
{
  username,
  lib,
  pkgs,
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
    # Forgejo, gitea-mirror and Invidious moved to asus on 2026-12-15: they are
    # the random-I/O services, and asus is the fleet's only SSD.
    ./searxng.nix
    ./seafile.nix
    ./jitsi.nix
    ./study.nix
    ./backup.nix
  ];

  boot.loader.efi.efiSysMountPoint = "/boot";

  # --- boot on a seek-bound system disk ------------------------------------
  # The system disk is a WD2500BEVS (2008, 5400 rpm, ~35 MB/s) and every boot
  # starts with a cold page cache. Under systemd's default parallelism the
  # heavy starters all read at once and spend the boot seeking against each
  # other: on 2026-12-16 dockerd printed its first line **54 s** after systemd
  # forked it, php-fpm took 66 s to reach "ready to handle connections", and
  # tailscaled 39 s to print "Program starting" — all three were waiting on the
  # same head, not on their own work. Chain them so each cold read finishes
  # before the next begins. The order starts with mariadb because its data is
  # what srv-backup.mount (and therefore the 1 TB) has just been mounted for;
  # seafile.service already waits for both docker and tailscaled, so it stays
  # last on its own dependencies.
  #
  # Measured on the same box, one reboot each way (2026-12-16): parallel
  # **2 min 14 s**, chained **1 min 59.6 s**, and every chained unit's own time
  # collapsed because it was no longer queueing behind the others — docker
  # 85.6 s -> 34.6, php-fpm 66.8 -> 6.2, home-manager 65.3 -> 5.8, tailscaled
  # 40.4 -> 3.8, mariadb 40.0 -> 24.6. The sum of those five went from 298 s to
  # 75 s inside the same wall clock, which is the evidence that this was
  # contention and not slow software.
  systemd.services.docker.after = ["mysql.service"];
  systemd.services.home-manager-mugdad.after = ["docker.service"];
  systemd.services.tailscaled.after = ["home-manager-mugdad.service"];

  # This box's firmware is booting in LEGACY/CSM mode: the 2026-12-09 installer
  # ISO came up with no /sys/firmware/efi and `efibootmgr` reporting "EFI
  # variables are not supported on this system". systemd-boot is UEFI-only, so a
  # disk written that way is invisible to the firmware and the box does not boot.
  #
  # Use GRUB and cover BOTH modes: the flake installs the UEFI removable image on
  # the ESP (`efiInstallAsRemovable`, so no NVRAM entry and no efivars are needed
  # at install time), and the host bootstrap additionally installs the i386-pc
  # core into the MBR. Whichever mode the firmware selects, there is a loader.
  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    efiInstallAsRemovable = true;
    # Not used for the EFI install; present to satisfy the module's assertion.
    # The BIOS core is installed separately into the MBR.
    devices = ["/dev/disk/by-id/ata-WDC_WD2500BEVS-00UST0_WD-WXE507D32331"];
  };
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;

  # The 1 TB Seagate (ST1000LM035) that replaced the 80 GB WD. One ext4 volume
  # labelled `backup`, mounted by label because the sdX names swap between
  # boots (the WD and the Seagate have traded a/b already). `nofail` keeps an
  # unplugged or slow drive from stalling boot.
  fileSystems."/srv/backup" = {
    device = "/dev/disk/by-label/backup";
    fsType = "ext4";
    options = ["nofail" "x-systemd.device-timeout=10s" "noatime"];
  };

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

  # Docker carries the two composed services (Seafile, Invidious). The named
  # volumes came over from asus as raw directories, so their contents are
  # already in place before the first `compose up`.
  virtualisation.docker.enable = true;
  # Images, containers and named volumes live on the 1 TB Seagate (139 MB/s)
  # rather than the 250 GB WD (spinning, ~2008). Invidious's Postgres volume
  # is a named volume, so it moves with this.
  virtualisation.docker.daemon.settings = {
    data-root = "/srv/backup/server/docker";
  };

  # The service index: nginx on :80 over the tailnet, rendered from
  # lib/server-index.nix so a rebuild is the publish.
  services.nginx = {
    enable = true;
    virtualHosts = {
      index = {
        default = true;
        root = pkgs.writeTextDir "index.html" (import ../../lib/server-index.nix {});
        extraConfig = "index index.html;";
        locations."/cv/" = {
          alias = "/home/mugdad/projects/cv/";
          index = "index.html";
        };
      };
      # seafile.lan resolves here (blocky); seahub itself stays bound to the
      # tailnet address on :8090, so nginx proxies to that address.
      "seafile.lan" = {
        extraConfig = "client_max_body_size 0;";
        locations."/".proxyPass = "http://100.92.132.38:8090";
      };
    };
  };
  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [80];

  # The HDD now holds every service's state, so watch it. No mail transport on
  # this box: findings land in the journal.
  services.smartd = {
    enable = true;
    notifications.wall.enable = false;
  };
}
