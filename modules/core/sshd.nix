{username, ...}: {
  services.openssh = {
    enable = true;
    openFirewall = true;

    settings = {
      PasswordAuthentication = true;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowUsers = [username];
      # OpenSSH 10's own penalty engine, independent of fail2ban: each failed
      # attempt delays the next one (authfail:5s, min:15s, max:600s). A phone
      # retrying after a stale password then waits minutes and reports "auth
      # timed out" instead of "permission denied". Tailnet peers are exempt,
      # exactly like the fail2ban ignoreIP below; the LAN is still braked.
      PerSourcePenaltyExemptList = "100.0.0.0/8";
    };
  };

  # Password auth is still the only path on victus, so brake repeated failures.
  services.fail2ban = {
    enable = true;
    maxretry = 5;
    bantime = "1h";
    # Tailscale is WireGuard-authenticated, so a phone typing a stale
    # password should not lock itself out for an hour. The whole 100/8 is
    # exempt (Tailscale's CGNAT range is 100.64.0.0/10 inside it), so any
    # tailnet address is safe; the LAN and IPv6 remain protected.
    ignoreIP = [
      "127.0.0.0/8"
      "::1"
      "100.0.0.0/8"
    ];
  };
}
