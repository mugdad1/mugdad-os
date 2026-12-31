# Repository Agent Guide

NixOS flake for the household fleet: `victus`, `t480s`, `asus`, `grandpa`,
`oldpc`, and `tower`. Long-form history and decisions live in the wiki at
`~/projects/wiki/projects/mugdad-os.md`; this file covers working in the repo.

## Where changes belong

- `flake.nix` wires inputs, `mkHost`, `packages`, `devShells`, and `checks`.
- `hosts/<host>/` is **explicit-import only**. A file dropped next to
  `default.nix` is invisible until that host's `imports` names it. Host-local
  services, kernel params, and hardware quirks belong here.
- `modules/core/` is the shared system layer imported by every host.
- `modules/desktop/` is the shared desktop system layer (laptops + tower).
- `modules/home/` is Home Manager; files are auto-imported by `scanPaths`
  except where a host lists `variables.homeModules` explicitly (tower does).
  Put shared desktop/terminal behavior in the appropriate module instead of
  duplicating it per host.
- `scripts/` is explicit: a new script needs a wrapper entry in
  `scripts/default.nix`, `modules/core/packages.nix`, or
  `hosts/common/server-packages.nix`.
- `lib/` holds shared helpers and the Gruvbox palette; `pkgs/` holds
  `callPackage` packages.
- `docs/WORKAROUNDS.md` records pins, workarounds, and known gaps with removal
  conditions. Add or update a row in the same change when you introduce one.

Two import traps are easy to miss:

- `grandpa` imports `modules/core` only: no desktop, no Home Manager.
- `scripts/` is outside the scanned trees and must stay explicitly wired.

`modules/home/terminal/lazyvim.nix` links `~/.config/nvim` to
`~/mugdad-os/modules/home/terminal/lazyvim-config` with an out-of-store
symlink. Edit the repo files, not `~/.config/nvim`; LazyVim may write
`lazy-lock.json` there, which is expected.

## Commands

```bash
just --list                    # recipes and descriptions
just fmt                       # treefmt: alejandra, shfmt, stylua, taplo
just test                      # nix flake check (lint check)
just eval-host t480s           # evaluate one host's toplevel derivation path
just build-host t480s          # build one host without switching
just history                   # system profile generations
just verify-store              # nix store verify --all
```

Run `nix develop -c just fmt` and `nix develop -c just test` before handing off
Nix changes (`just fmt` needs `stylua`/`taplo` from the dev shell; `just test`
works outside it too). `just eval-host <host>` is a cheap check for every
affected host; `just build-host <host>` is the full closure check and can be
slow. Direct equivalents:

```bash
treefmt --fail-on-change
statix check .
deadnix --fail --exclude 'hosts/*/hardware-configuration.nix' .
nix flake check
```

Deploying changes running machines (`mcli rebuild`, `just rebuild <host>`,
`nixos-rebuild switch`) is not a validation step — ask the user before
switching or restarting services. `mcli rebuild` can target another host over
the tailnet, building locally and switching the target.

## Conventions

- Nix is formatted by alejandra; follow the surrounding style and keep comments
  that explain *why* a quirk exists.
- Check whether nixpkgs or the upstream module already has an option before
  adding a custom override or unit.
- Use `lib.mkDefault` for defaults; reserve `lib.mkForce` for deliberate
  overrides (e.g. Bluetooth off fleet-wide).
- Never commit credentials or host secrets. The repo is public. Runtime state
  such as `~/.seafile-cli`, `~/.config/router-reboot/pass`,
  `/var/lib/minecraft/rcon.password`, and `/etc/jitsi/.env` stays off-repo.
- Keep long-form prose in `README.md`, `docs/`, or the wiki; keep
  `docs/WORKAROUNDS.md` concrete and maintainable.
