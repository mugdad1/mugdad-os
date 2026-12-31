# Tandoor Recipes — self-hosted recipe manager on :8080, LAN + tailnet (same
# posture as Forgejo, gitea-mirror and Invidious since 2026-12-15).
#
# Native NixOS service with local PostgreSQL (peer auth, no DB password).
# Recipe images live in /var/lib/tandoor-recipes/media and nginx serves them
# at /media/; gunicorn stays on the app port. The Django SECRET_KEY is
# generated once into /var/lib/tandoor-recipes/env and loaded through
# EnvironmentFile, so no secret is tracked in this repo.
#
# First visit redirects to /setup for the first superuser; signup stays off
# (upstream default ENABLE_SIGNUP=0) after that.
{
  config,
  lib,
  pkgs,
  ...
}: let
  port = 8080;
  stateDir = "/var/lib/tandoor-recipes";
  envFile = "${stateDir}/env";

  # Host headers accepted by Django: the .lan vhost, Tailscale MagicDNS, the
  # tailnet IP from the server index, and loopback for local checks.
  allowedHosts = [
    "tandoor.lan"
    "asus.tailbc99bb.ts.net"
    "100.92.54.61"
    "127.0.0.1"
    "localhost"
  ];
in {
  services.tandoor-recipes = {
    enable = true;
    address = "0.0.0.0";
    inherit port;
    database.createLocally = true;
    extraConfig = {
      ALLOWED_HOSTS = lib.concatStringsSep "," allowedHosts;
      # Keep public signup off; /setup still creates the first superuser.
      ENABLE_SIGNUP = "0";
      # nginx serves MEDIA_ROOT directly (upstream's recommended setup).
      GUNICORN_MEDIA = "0";
    };
  };

  # systemd reads EnvironmentFile before ExecStartPre (the DB migration), so
  # the key has to exist before tandoor-recipes.service starts. This oneshot
  # creates it in the service user's StateDirectory on first boot only.
  systemd.services.tandoor-recipes-secret = {
    description = "Generate Tandoor Recipes SECRET_KEY env file";
    wantedBy = ["multi-user.target"];
    before = ["tandoor-recipes.service"];
    path = [pkgs.coreutils pkgs.openssl];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = config.services.tandoor-recipes.user;
      Group = config.services.tandoor-recipes.group;
      StateDirectory = "tandoor-recipes";
      StateDirectoryMode = "0750";
      UMask = "0027";
    };
    script = ''
      set -eu
      if [ ! -s ${envFile} ]; then
        umask 077
        mkdir -p ${stateDir}
        key=$(openssl rand -base64 48 | tr -d '\n')
        printf 'SECRET_KEY=%s\n' "$key" > ${envFile}
        chmod 600 ${envFile}
        echo "Tandoor: generated ${envFile} (0600)"
      fi
    '';
  };

  systemd.services.tandoor-recipes = {
    requires = ["tandoor-recipes-secret.service"];
    after = ["tandoor-recipes-secret.service"];
    serviceConfig = {
      EnvironmentFile = envFile;
      # The module forces UMask=0066, leaving media files 0600 and unreadable
      # to nginx's worker. 0027 gives the shared group read/traverse; the env
      # file above is explicitly 0600 so it stays private to the service.
      UMask = lib.mkForce "0027";
      StateDirectoryMode = "0750";
    };
  };

  # nginx serves /media/ from StateDirectory, so it needs the Tandoor group.
  # Put it on the unit rather than only user.extraGroups so a switch restarts
  # nginx with the new supplementary group instead of inheriting the old one
  # from an in-place reload. No other user gets access to the state directory.
  systemd.services.nginx.serviceConfig.SupplementaryGroups = [config.services.tandoor-recipes.group];

  # LAN + tailnet (no router forward), matching the other native services.
  networking.firewall.allowedTCPPorts = [port];
}
