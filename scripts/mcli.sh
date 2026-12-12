#!/usr/bin/env bash
# mcli - NixOS system management

set -euo pipefail

FLAKE_DIR="$HOME/mugdad-os"
HOSTNAME=$(hostname)
VERSION="1.1.0"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

info() { echo -e "${CYAN}[INFO]${NC} $*"; }
ok() { echo -e "${GREEN}[OK]${NC} $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }
err() { echo -e "${RED}[ERROR]${NC} $*" >&2; }

usage() {
    cat << EOF
mcli v${VERSION} - NixOS system management

Usage: mcli <command> [options]

Commands:
  rebuild [host] [builder]
                  Rebuild NixOS. No host = this machine. With a host, the config
                  is built on the machine you run this from by default
                  (builder = "here"), then switched there over the tailnet.
                  Pass "target" to build on the target itself, or another
                  host name (e.g. "victus") to build there
  update [host]   Update flake inputs, rebuild, and update Flatpak apps
  diag           System diagnostics
  cleanup        Clean old generations
  trim           SSD TRIM
  help           Show this help

Hosts: $(host_names)

Examples:
  mcli rebuild                 # this machine, built here
  mcli rebuild grandpa         # build here, then switch grandpa
  mcli rebuild grandpa target  # build on grandpa instead
  mcli rebuild asus victus     # build on victus, switch asus
  mcli update
  mcli diag
  mcli cleanup
  mcli trim
EOF
}

# Host directories in the flake, minus the shared "common" tree, in a form
# that is safe to print and to validate a name against.
host_names() {
    local dir name names=()
    for dir in "${FLAKE_DIR}"/hosts/*/; do
        name=$(basename "${dir}")
        [ "${name}" = "common" ] && continue
        names+=("${name}")
    done
    echo "${names[*]}"
}

# Remote hosts are reached over the tailnet, never by LAN address: the
# target is "<host>.<MagicDNSSuffix>", with the suffix read from tailscale
# so the domain is not hardcoded anywhere.
tailnet_suffix() {
    tailscale status --json 2> /dev/null |
        sed -n 's/.*"MagicDNSSuffix"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' |
        sed -n 1p
}

cmd_rebuild() {
    local host="${1:-${HOSTNAME}}"
    local where="${2:-here}"
    where="${where#--}"
    if [ "${host}" = "${HOSTNAME}" ]; then
        info "Rebuilding NixOS for ${host}..."
        nh os switch "${FLAKE_DIR}"
    else
        [ -d "${FLAKE_DIR}/hosts/${host}" ] ||
            {
                err "Unknown host: ${host} (expected one of: $(host_names))"
                exit 1
            }
        local suffix
        suffix=$(tailnet_suffix)
        [ -n "${suffix}" ] ||
            {
                err "No tailnet DNS suffix — is tailscale up?"
                exit 1
            }
        local target="${host}.${suffix}"
        local build_flags=()
        case "${where}" in
            here)
                info "Building ${host} here and copying the result to ${target}..."
                ;;
            target)
                info "Building ${host} on ${target} and switching it there..."
                build_flags=(--build-host "${target}")
                ;;
            *)
                [ -d "${FLAKE_DIR}/hosts/${where}" ] ||
                    {
                        err "Unknown builder: ${where} (use here, target, or one of: $(host_names))"
                        exit 1
                    }
                info "Building ${host} on ${where} and switching ${target}..."
                build_flags=(--build-host "${where}.${suffix}")
                ;;
        esac
        nh os switch "${FLAKE_DIR}" \
            --hostname "${host}" \
            --target-host "${target}" \
            "${build_flags[@]}" \
            --elevation-strategy passwordless
    fi
    ok "Rebuild complete"
}

cmd_update() {
    local host="${1:-${HOSTNAME}}"
    info "Updating flake inputs..."
    pushd "${FLAKE_DIR}" > /dev/null
    # nixos-hardware and rust-overlay are gone from the flake entirely.
    nix flake update \
        nixpkgs home-manager nix-flatpak nix-index-database \
        zen-browser
    popd > /dev/null
    info "Rebuilding with updated inputs..."
    cmd_rebuild "${host}"

    # Flatpak apps live outside Nix, so they need their own update pass —
    # and only on the machine running this, never on a remote target.
    if [ "${host}" != "${HOSTNAME}" ]; then
        ok "Flake update complete (skipped Flatpak: remote host)"
        return
    fi
    if command -v flatpak > /dev/null 2>&1; then
        info "Updating Flatpak apps..."
        # sudo drops the session bus, which makes flatpak die with
        # "dbus-launch --autolaunch" errors; give it a private session bus.
        sudo dbus-run-session -- flatpak update -y --noninteractive ||
            warn "Flatpak update had errors (see output above)"
        ok "Flatpak update complete"
    else
        warn "flatpak is not installed, skipping"
    fi
}

cmd_diag() {
    echo -e "${CYAN}=== System Info ===${NC}"
    inxi -S 2> /dev/null || echo "inxi not installed"
    echo ""
    echo -e "${CYAN}=== Memory ===${NC}"
    free -h
    echo ""
    echo -e "${CYAN}=== Disk Usage ===${NC}"
    df -h / /boot 2> /dev/null
    echo ""
    echo -e "${CYAN}=== Nix Store ===${NC}"
    du -sh /nix/store 2> /dev/null || echo "cannot size /nix/store"
    df -h /nix/store 2> /dev/null | tail -1
    echo ""
    echo -e "${CYAN}=== Generations ===${NC}"
    nix profile history --profile /nix/var/nix/profiles/system 2> /dev/null | tail -5 || echo "Cannot list generations"
    echo ""
    echo -e "${CYAN}=== NixOS Version ===${NC}"
    nixos-version 2> /dev/null || echo "Not on NixOS"
    echo ""
    echo -e "${CYAN}=== Kernel ===${NC}"
    uname -r
}

cmd_cleanup() {
    local keep=${1:-1}
    info "Cleaning generations (keeping last ${keep})..."
    nh clean all --keep-since 1d --keep "$keep"
    ok "Cleanup complete"
}

cmd_trim() {
    info "Running SSD TRIM..."
    sudo fstrim -av
    ok "TRIM complete"
}

case "${1:-help}" in
    rebuild) cmd_rebuild "${2:-}" "${3:-}" ;;
    update) cmd_update "${2:-}" ;;
    diag) cmd_diag ;;
    cleanup) cmd_cleanup "${2:-1}" ;;
    trim) cmd_trim ;;
    help | -h | --help) usage ;;
    *)
        err "Unknown command: $1"
        usage
        exit 1
        ;;
esac
