# Fish aliases `rm` to `trash-put` on every host (modules/home/terminal/fish.nix),
# so the trash would grow forever without a retention job. Purge entries older
# than 30 days once a day as the interactive user, matching the trash-cli
# commands they already use (`trash-list`, `trash-restore`, `trash-empty`).
{
  pkgs,
  username,
  ...
}: let
  retentionDays = 30;
in {
  systemd.services.trash-empty = {
    description = "Purge trash items older than ${toString retentionDays} days";
    after = ["local-fs.target"];
    serviceConfig = {
      Type = "oneshot";
      User = username;
      Environment = [
        "HOME=/home/${username}"
        "XDG_DATA_HOME=/home/${username}/.local/share"
      ];
    };
    script = ''
      ${pkgs.trash-cli}/bin/trash-empty ${toString retentionDays} -f
    '';
  };

  systemd.timers.trash-empty = {
    description = "Daily trash retention cleanup";
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "daily";
      RandomizedDelaySec = "15min";
      Persistent = true;
    };
  };
}
