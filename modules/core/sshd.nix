{username, ...}: {
  services.openssh = {
    enable = true;
    openFirewall = true;

    settings = {
      PasswordAuthentication = true;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowUsers = [username];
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
