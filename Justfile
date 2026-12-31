# Small command runner for mugdad-os. Deployments stay in mcli (`mcli rebuild`);
# these recipes cover validation and routine Nix maintenance.
set shell := ["sh", "-cu"]

# List available recipes
default:
    @just --list

# Format the tree with treefmt (alejandra, shfmt, stylua, taplo)
fmt:
    treefmt

# Run the flake checks (lint: treefmt, statix, deadnix)
test:
    nix flake check

# Evaluate a host's system closure without building it
eval-host host:
    nix eval --raw ".#nixosConfigurations.{{host}}.config.system.build.toplevel.drvPath"
    @echo

# Build a host's system closure without switching to it
build-host host:
    nix build ".#nixosConfigurations.{{host}}.config.system.build.toplevel" --no-link --print-build-logs

# Deploy a host through mcli (builds here, copies over the tailnet)
rebuild host:
    mcli rebuild {{host}}

# Build and set as boot default without switching now (activates on reboot)
rebuild-boot host:
    mcli rebuild-boot {{host}}

# List system, user and Home Manager generations
list-gens:
    mcli list-gens

# Write a diagnostic report to ~/diag.txt
diag:
    mcli diag --save

# Remove old generations, keeping the last N (default 1)
cleanup keep="1":
    mcli cleanup {{keep}}

# Trim SSDs
trim:
    mcli trim

# Show the system profile generations
history:
    nix profile history --profile /nix/var/nix/profiles/system

# Remove system and user generations older than seven days
gc:
    sudo nix-collect-garbage --delete-older-than 7d
    nix-collect-garbage --delete-older-than 7d

# Verify every path in the Nix store
verify-store:
    nix store verify --all
