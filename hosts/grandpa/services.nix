# grandpa-only systemd units. Shared units live in modules/core.
_: {
  # journald defaults to volatile unless /var/log/journal exists.
  services.journald.settings.Journal.Storage = "persistent";
}
