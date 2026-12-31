# mugdad-os

Personal NixOS flake for four machines. **Not for public use.** Originally
forked from [Frost-Phoenix/nixos-config](https://github.com/Frost-Phoenix/nixos-config).

Long-form documentation lives in the wiki: `~/projects/wiki/projects/mugdad-os.md`
(history and decisions: `~/projects/wiki/decisions.md`). In-repo agent notes
live in `AGENTS.md`, and pins/workarounds with removal conditions live in
`docs/WORKAROUNDS.md`.

## Hosts

All four deploy from `main`.

| Host | Role | Platform |
| --- | --- | --- |
| `victus` | Daily laptop — Cinnamon + Hyprland, home-manager, Intel iGPU + RTX 3050 | HP Victus 15, i5-12500H |
| `t480s` | Second laptop — Cinnamon + Hyprland, home-manager, Intel iGPU only | ThinkPad T480s |
| `asus` | Headless server — Minecraft Forge 26.3 + Geyser/relay, Forgejo, gitea-mirror, Invidious, Tandoor Recipes, blocky, router reboot timer | ASUS X509, i3-8xxxU |
| `grandpa` | Headless server — Seafile, Immich, SearXNG, Jitsi, nginx, blocky, Docker | Custom i3-2120 |

`grandpa` imports `modules/core` only: no desktop, no home-manager. Its
`variables.nix` declares no `browser`/`terminal`/`launcher`, and
`modules/core/user.nix` imports `modules/home` only when `variables ? browser`.

## Layout

```
flake.nix                 # mkHost: hosts/<host>; specialArgs host/inputs/variables
Justfile                  # just fmt / test / eval-host / build-host / rebuild
AGENTS.md                 # repo guide for agents and contributors
docs/WORKAROUNDS.md       # pins, workarounds, and known gaps
lib/default.nix           # scanPaths — recursive module auto-import
lib/gruvbox.nix           # palette
lib/server-index.nix      # grandpa's index page
hosts/
  victus/                 # default.nix, battery-charge-limit.nix, hardware-configuration.nix, variables.nix
  t480s/                  # default.nix, hardware-configuration.nix, variables.nix
  asus/                   # default.nix, packages.nix, minecraft.nix,
                          #   minecraft-backup.nix, router-reboot.nix, forgejo.nix, gitea-mirror.nix,
                          #   invidious.nix, invidious-sql/, tandoor.nix, hardware-configuration.nix,
                          #   variables.nix
  grandpa/                # default.nix, packages.nix, overrides.nix, services.nix,
                          #   seafile.nix, immich.nix, searxng.nix, jitsi.nix, backup.nix,
                          #   hardware-configuration.nix, variables.nix
modules/
  core/                   # shared system layer — every host (17 files)
  desktop/                # desktop environment — laptops only (9 files)
  home/                   # home-manager stack — only where variables declare a desktop
    terminal/             # alacritty, cli, dev, fish, glow, lazyvim, shell
    apps/                 # browser, git, gui, homepage, vscodium, xdg
    desktop/              # theme, osd, variables.nix, hyprland/ (hyprlock + hypridle), waybar/, rofi/, swaync/
pkgs/                     # callPackage files: gitea-mirror.nix
scripts/                  # shell scripts (see import rule 3)
  ac.sh                   # wrapped in modules/core/packages.nix (all hosts)
  checkup.sh              # wrapped in hosts/common/server-packages.nix (servers)
  *.sh                    # the rest wrapped by scripts/default.nix
assets/fonts/ assets/wallpapers/
```

## Import rules

These are opposite on purpose. Getting either wrong fails silently — a green
build says nothing about a file that was never imported.

1. **`hosts/<name>/` — explicit imports only.** A directory module resolves to
   its `default.nix` only; it does not sweep up siblings. Every file under
   `hosts/<name>/` must be named in that host's `imports` list.
2. **`modules/{core,desktop,home}/` — recursive `scanPaths`.** Any `.nix` file
   dropped in these trees is imported; a subdirectory with its own
   `default.nix` owns its children. `modules/home/default.nix` additionally
   imports `scripts/default.nix`, which is outside the tree.
3. **`scripts/` — explicit.** Most scripts are wrapped by name in
   `scripts/default.nix` (home-manager). `scripts/ac.sh` and
   `scripts/checkup.sh` are instead wrapped in `modules/core/packages.nix` and
   `hosts/common/server-packages.nix` so they also exist on hosts with no
   home-manager; adding a new script means adding it in one of those files.

Verify a new unit with `nix eval` on `config.systemd.services.<name>` rather
than trusting the build result.

## Rebuild

```bash
mcli rebuild                 # nh os switch ~/mugdad-os; host from hostname
mcli rebuild grandpa         # build on grandpa, switch it over the tailnet
mcli rebuild grandpa here    # build here instead
mcli rebuild asus victus     # build on victus, switch asus
mcli update                  # flake update + rebuild

sudo nixos-rebuild switch --flake ~/mugdad-os#victus
sudo nixos-rebuild switch --flake ~/mugdad-os#t480s
sudo nixos-rebuild switch --flake ~/mugdad-os#grandpa
sudo nixos-rebuild switch --flake ~/mugdad-os#asus
```

## Secrets

None are tracked. The repo is public and declares no credential and no secret
tooling. `seafile-client` authenticates through the token the Seafile CLI keeps
in `~/.seafile-cli` (`seaf-cli login` once per host); SearXNG uses a fixed
cookie-signing key in `hosts/grandpa/searxng.nix`, which is not a credential.

## Development

```bash
just --list                  # recipes and descriptions
just fmt                     # treefmt (alejandra/shfmt/stylua/taplo)
just test                    # nix flake check (lint check)
just eval-host t480s         # evaluate one host without building
just build-host t480s        # build one host closure without switching

# equivalents:
nix develop                  # alejandra, just, shfmt, stylua, taplo, statix, deadnix, shellcheck, nixd
nix fmt
statix check
deadnix --fail --exclude 'hosts/*/hardware-configuration.nix' .
nix flake check
```

Run `just fmt` inside `nix develop` (or use `nix develop -c just fmt`):
`treefmt` needs `stylua`/`taplo` on `PATH`.
`treefmt.toml` and `statix.toml` exclude the generated
`hosts/*/hardware-configuration.nix`, because `nixos-generate-config` owns
their layout.

`~/.config/nvim` is an out-of-store symlink to
`~/mugdad-os/modules/home/terminal/lazyvim-config`, so LazyVim edits and
`lazy-lock.json` stay in the repo checkout and hot-reload without a rebuild.
Edit the repo files, not `~/.config/nvim`.

`install.sh` is a whiptail installer for a fresh machine. It detects the host
from DMI, rewrites `username`, copies `/etc/nixos/hardware-configuration.nix`
into the host directory, and runs the first switch. Regenerate
`hardware-configuration.nix` on the target and diff — never hand-write it.

`asus` is the exception: it mounts by label (`ASUSBOOT`, `asus-root`,
`asus-storage`), so the installer keeps its hand-written
`hardware-configuration.nix` instead of replacing it with the UUID-based one.
That is what lets the SSD and HDD be swapped, or the HDD moved into a USB
enclosure, without editing the config.
