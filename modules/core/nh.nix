{pkgs, ...}: {
  programs.nh = {
    enable = true;
    clean = {
      enable = true;
      # Keep a two-week-old known-good system, and never fewer than 10.
      extraArgs = "--keep-since 14d --keep 10";
    };
  };

  environment.systemPackages = with pkgs; [
    nix-output-monitor
    nvd
    # `nh` diffs a remote deploy against the running generation with
    # `dix snapshot`, so every host that `mcli rebuild` can target needs it —
    # not just the servers. Without it nh prints "Skipping diff: ...
    # dix: Unknown command" and switches anyway.
    dix
  ];
}
