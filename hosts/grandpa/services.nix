# grandpa-only systemd units. Shared units live in modules/core.
_: {
  # study lives in ./study.nix again (back from asus 2026-12-06).

  # journald defaults to volatile unless /var/log/journal exists.
  services.journald.settings.Journal.Storage = "persistent";
}
