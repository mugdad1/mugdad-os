# ASUS X509 (i3-8xxxU, 8 GiB, RTL8821CE) — headless box: the board, RAM, Wi-Fi
# card and the 512 GB SK hynix SATA SSD, nothing else. No screen, no keyboard,
# and **no battery pack** — the EC still exposes BAT0 with `present=1`, but it
# reports 0 energy and no capacity, so there is nothing to charge-limit.
# Second disk fitted 2026-12-22 (Toshiba 500 GB): /srv/storage below, was a
# reserved slot until then. Immich's library sits there, but the service is
# stopped (see imports below) so the box focuses on Minecraft.
#
# As of 2026-12-15 this host runs the Minecraft server plus the services that
# are pure random I/O: Forgejo, gitea-mirror and Invidious. They were grandpa's
# worst boot units (96 s, then 87 s at the head of its critical chain) and this
# box is the only one in the fleet with an SSD. Mealie joined them on the same
# box; Seafile stays on grandpa, where the 1 TB data disk is.
#
# Imports modules/core plus host-local siblings; never modules/desktop.
{
  lib,
  pkgs,
  username,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ../../modules/core
    ./packages.nix
    ./minecraft.nix
    ./minecraft-backup.nix
    ./geyser.nix
    ./router-reboot.nix
    ./forgejo.nix
    ./gitea-mirror.nix
    ./invidious.nix
    ./mealie.nix
    # Immich + Jitsi removed 2026-12-23 (row 371): Immich deleted forever,
    # Jitsi moved to grandpa (jitsi.nix there). asus focuses on Minecraft.
  ];

  boot.loader.efi.efiSysMountPoint = "/boot";

  # The root disk is an SSD; the platter is storage only.
  boot.kernelParams = [
    "rootflags=noatime"
    "nowatchdog"
    "psi=1"
  ];

  # RTL8821CE (10ec:c821) is driven by the in-tree rtw88_8821ce; the
  # out-of-tree rtl8821ce package was dropped from nixpkgs. Both quirks below
  # cost this chip its link: PCIe ASPM drops it under load, deep power save
  # stalls it when idle. There is no wired uplink to fall back to.
  boot.kernelModules = ["rtw88_8821ce"];
  boot.extraModprobeConfig = ''
    options rtw88_pci disable_aspm=1
    options rtw88_core disable_lps_deep=1
  '';

  # acpi_tad (ACPI Time and Alarm Device) registers itself as rtc0, so it wins
  # both /dev/rtc and the kernel's boot-time clock read — but its clock cannot
  # actually be read or written (`hwclock --rtc /dev/rtc0` times out, while
  # rtc_cmos reads fine). Every cold boot therefore came up at
  # 2026-11-05 16:25 until NTP stepped it: the journal timestamps for those
  # minutes are wrong, and a calendar timer fires when the clock jumps past its
  # elapse, which is how `invidious-restart` ran at 05:43 on 2026-12-16
  # instead of 04:40. Blacklisting it leaves rtc_cmos as rtc0. Nothing here
  # uses wake alarms.
  boot.blacklistedKernelModules = ["acpi_tad"];

  # Reserved slot for a future disk. Label, not UUID, so the disk can move to
  # a USB enclosure without editing anything; nofail so no disk never blocks
  # boot.
  fileSystems."/srv/storage" = {
    device = "/dev/disk/by-label/asus-storage";
    fsType = "ext4";
    options = ["nofail" "x-systemd.device-timeout=10"];
  };

  # Off-disk copy of grandpa's snapshot (pushed by grandpa's backup-daily), so
  # a failure of grandpa's 1 TB platter does not take the fleet backups with
  # it. Lives beside asus's own Minecraft world backups on the 500 GB disk.
  systemd.tmpfiles.rules = [
    "d /srv/storage/backups 0755 root root -"
    "d /srv/storage/backups/grandpa 0755 root root -"
  ];

  # Invidious is the only containerised thing here, and its images plus the
  # PostgreSQL volume live on the root SSD; data-root stays at the default
  # /var/lib/docker rather than grandpa's 1 TB data disk.
  virtualisation.docker.enable = true;

  # No userland proxy: docker-proxy's UDP forwarding mangled Jitsi's ICE
  # media (checks connected, then the agent terminated ~3 s later, every
  # client, 2026-12-23). DNAT handles the TCP publishes the same way the
  # proxy did for every other service here.
  virtualisation.docker.daemon.settings.userland-proxy = false;

  # 8 GiB with no desktop: compressed swap protects the budget if a build
  # spikes, and the Minecraft JVM can use the rest of the RAM.
  zramSwap = {
    enable = true;
    algorithm = "lz4";
    memoryPercent = 50;
    priority = 100;
  };

  # The house resolver is still declared here (modules/core enables blocky on
  # every server) and answers the LAN as well as loopback. It took this role
  # over from grandpa on 2026-12-03.
  services.blocky.settings.ports.dns = lib.mkForce "0.0.0.0:53";
  # Answer the house on the LAN and the tailnet only. Scoping by interface
  # keeps blocky off any other link; a bare allowedTCPPorts = [53] opened DNS
  # on every interface. The current LAN NIC is the USB Ethernet adapter
  # enp0s20f0u3; wlan0 is kept for the built-in Wi-Fi if it is ever used.
  networking.firewall.interfaces."wlan0".allowedTCPPorts = [53 80];
  networking.firewall.interfaces."wlan0".allowedUDPPorts = [53];
  networking.firewall.interfaces."enp0s20f0u3".allowedTCPPorts = [53 80];
  networking.firewall.interfaces."enp0s20f0u3".allowedUDPPorts = [53];
  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [53 80];
  networking.firewall.interfaces."tailscale0".allowedUDPPorts = [53];

  # Front door for the .lan names blocky publishes. Each vhost proxies to the
  # local service, so the bare name works on :80; Forgejo and Invidious still
  # redirect to their configured MagicDNS URLs after login. Body size is
  # unlimited on Forgejo because git pushes over HTTP exceed nginx's 1 MiB
  # default.
  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    virtualHosts = {
      "forgejo.lan" = {
        extraConfig = "client_max_body_size 0;";
        locations."/".proxyPass = "http://127.0.0.1:3000";
      };
      "gitea.lan" = {
        locations."/".proxyPass = "http://127.0.0.1:4321";
      };
      "invidious.lan" = {
        locations."/".proxyPass = "http://127.0.0.1:8092";
      };
      "recipes.lan" = {
        extraConfig = "client_max_body_size 64M;";
        locations."/" = {
          proxyPass = "http://127.0.0.1:9000";
          proxyWebsockets = true;
          extraConfig = ''
            proxy_buffering off;
            proxy_read_timeout 300s;
          '';
        };
      };
    };
  };

  # Garbage collection is already fleet-wide: modules/core/nh.nix enables
  # programs.nh.clean (weekly, --keep-since 14d --keep 10). Turning on
  # nix.gc.automatic as well would run a second collector against the same
  # store, so it stays off here too.

  # smartd watches the SSD; there is no second disk to watch right now.
  # No mail transport on this box: findings land in the journal.
  services.smartd = {
    enable = true;
    notifications.wall.enable = false;
  };

  # It is a server: nothing may suspend it. There is no lid to switch on, and
  # this box has no pack, as BAT0 reports 0 energy.
  systemd.targets.sleep.enable = false;
  systemd.targets.suspend.enable = false;
  systemd.targets.hibernate.enable = false;
  systemd.targets.hybrid-sleep.enable = false;

  users.users.${username} = {
    extraGroups = ["users"];

    # victus holds the only keypair in the fleet; key auth means no password
    # typing on a box with no keyboard attached.
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHTAV1WMtmBZ3PMicT0QFN78AUU5eEZuzam2tu136yeZ"
    ];
  };

  # The only tool list this host adds itself; everything else comes from
  # ./packages.nix, which mirrors grandpa's server set.
  environment.systemPackages = with pkgs; [
    iw
    rsync
  ];
}
