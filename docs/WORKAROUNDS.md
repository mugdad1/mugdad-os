# Workarounds & known gaps

Temporary pins, workarounds, and unfinished gaps that are easy to forget. Each
row states what to remove or revisit so old workarounds do not linger.

- **Adding:** a change that introduces a pin, patch, quirk, or known gap adds a
  row here with a concrete removal condition.
- **Removing:** once the condition is met, delete the workaround and mark the
  row removed (or delete the row) in the same commit.
- **Reviewing:** re-check rows whose revisit trigger is due and update the
  status.

## Pins & patches

| ID | What & where | Why | Removal condition | Revisit | Status |
| --- | --- | --- | --- | --- | --- |
| WA-001 | `waypaper` version-string override (`2.7` → `2.8`) in `modules/home/apps/xdg.nix` | The 2.8 tag still reports `__version__ = "2.7"`, so Python metadata check fails | Drop once nixpkgs' waypaper reports the matching version | On a nixpkgs bump | active |
| WA-002 | `documentation.doc.enable = false` in `modules/core/packages.nix` | python3.14's Sphinx doc build is broken in nixpkgs (`search_scorer.js` missing) | Re-enable doc outputs once nixpkgs builds python3.14 docs cleanly | On a nixpkgs bump | active |
| WA-003 | BeamNG DXVK pinned to 2.6.2 and `d3dcompiler_47=n` in `hosts/victus/gaming.nix` | DXVK 3.x crashes this 2019 build with `0xC0000409`; Wine's vkd3d compiler rejects `deferred_decalV.hlsl` | Use current DXVK/Wine compiler when it runs the game without the override | On a DXVK, Wine, or game update | active |
| WA-004 | BeamNG download URL is a signed, expiring link with a SHA-256 pin in `hosts/victus/gaming.nix` | The archive host has no stable CDN; the default link expires 2027-01-27 | Replace with a stable URL or local archive; keep the SHA-256 check until then | 2027-01-27 | active |
| WA-005 | `localsend` wrapper adds `zlib` via `extraWrapProgramArgs` in `modules/home/apps/gui.nix` and `hosts/tower/default.nix` | nixpkgs `c555305` changed `extraWrapProgramArgs` to a list; LocalSend needs `zlib` in the wrapper library path | Drop the override once nixpkgs' LocalSend wrapper includes the library itself | On a nixpkgs bump | active |
| WA-006 | `gnome-online-accounts-gtk = prev.emptyDirectory` overlay in `modules/desktop/sessions.nix` | Cinnamon hard-codes the Online Accounts panel with no exclude hook | Drop once nixpkgs exposes an exclusion or stops pulling the package | On a Cinnamon module update | active |

## Workarounds

| ID | What & where | Why | Removal condition | Revisit | Status |
| --- | --- | --- | --- | --- | --- |
| WA-010 | `acpi_tad` blacklisted on asus in `hosts/asus/default.nix` | `acpi_tad` claims `rtc0` but its clock is unreadable; cold boots came up at 2026-11-05 and calendar timers fired on the jump | Drop if a kernel/driver fix makes `rtc0` reliable, or if wake alarms are needed and tested | On a kernel bump | active |
| WA-011 | `rtw88_pci disable_aspm=1` and `rtw88_core disable_lps_deep=1` on asus in `hosts/asus/default.nix` | RTL8821CE loses the Wi-Fi link under load or idle power save, and asus has no wired uplink | Drop after a driver/firmware update proves the link stable at defaults | On a kernel/firmware update | active |
| WA-012 | Victus `usbcore.old_scheme_first=1`, `use_both_schemes=1`, `initial_descriptor_timeout=10000`, `autosuspend=-1` in `hosts/victus/default.nix` | Low-speed devices on the Type-C port fail enumeration on the default path | Drop once the port enumerates those devices with stock kernel params | On a kernel bump or hardware change | active |
| WA-013 | `LD_PRELOAD` of system SDL 3.4.20 for TLauncher in `hosts/victus/gaming.nix` | Minecraft 26.3's bundled LWJGL ships SDL 3.4.14, whose relative-mouse path stops at screen edges (SDL#16163, fixed 3.4.18) | Drop when Minecraft/LWJGL ships SDL ≥ 3.4.18 | On a Minecraft/LWJGL update | active |
| WA-014 | TLauncher launches with `-Djava.net.preferIPv6Addresses=true` in `hosts/victus/gaming.nix` | Local DNS resolves IPv6 while the A record is blocked, so preferring IPv6 reaches auth | Drop once local DNS resolves both families or the launcher needs no preference | On a DNS/router change | active |

## Known gaps / WIP

| ID | What & where | Why / risk | Removal condition | Revisit | Status |
| --- | --- | --- | --- | --- | --- |
| WA-020 | Jitsi runs from a mutable upstream checkout at `/etc/jitsi` with local compose/env edits (`hosts/grandpa/jitsi.nix`) | Patching the compose file by hand can conflict on `git pull`; cert renewal is manual (`tailscale cert`) | Move the Jitsi config into a declarative Nix module or packaged compose; automate cert renewal | Before any Jitsi upgrade | active |
| WA-021 | Geyser LAN jar is a prebuilt patched jar in `/var/lib/geyser/` (`hosts/asus/geyser.nix`) | TODO in the module: build the patched NetherNet LAN jar from source instead of keeping it in mutable state | Build the jar from source in Nix and point the service at the store path | On a Geyser update | active |
| WA-022 | `grandpa` snapshots live on the same 1 TB drive as the live data; latest is mirrored to asus's 500 GB HDD (`hosts/grandpa/backup.nix`) | Protects against single-drive failure, but both disks are in the same house and there is no off-site encrypted copy | Add an off-site encrypted backup and restore test | Quarterly | active |
| WA-023 | Invidious companion built locally from vendored PR #417 source plus a visionOS `fexp=52227522` visitor-retry patch, with `JOBS_YOUTUBE_SESSION_PO_TOKEN_ENABLED=false` (`hosts/asus/invidious.nix`, `hosts/asus/invidious-companion-src/`) | Upstream companion's PO-token validation is broken (#413); YouTube's `fexp=52227522` experiment 403s googlevideo byte ranges past ~1 MiB, which stalls playback after ~12 s | Switch back to the upstream companion image once it validates PO tokens or otherwise returns unrestricted formats without the local patch | On any companion upgrade | active |
