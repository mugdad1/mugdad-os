#!/usr/bin/env bash
# mcli - NixOS system management

set -euo pipefail

FLAKE_DIR="$HOME/mugdad-os"
HOSTNAME=$(hostname)
VERSION="1.2.0"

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
  rebuild [host] [nh options]
                  Rebuild NixOS. No host = this machine. With a host, the
                  config is built on this machine, copied over the tailnet and
                  switched there
  rebuild-boot [host] [nh options]
                  Like rebuild, but set the configuration as the boot default
                  (activates on next restart) instead of switching now
  update [host] [nh options]
                  Update flake inputs, rebuild, and update Flatpak apps
  diag [--save]   System diagnostics (--save writes ~/diag.txt)
  list-gens       List system, user and Home Manager generations
  cleanup [keep]  Clean old generations (default keep: 1)
  trim            SSD TRIM
  hosts           List host directories in the flake
  help            Show this help

Build options (rebuild, rebuild-boot, update):
  --dry, -n       Show what would be done without doing it
  --ask, -a       Ask for confirmation before proceeding
  --cores N       Limit the build to N CPU cores
  --verbose, -v   Verbose output
  --no-nom        Disable the build progress monitor (maps to --no-rom)

Hosts: $(host_names)

Examples:
  mcli rebuild                 # this machine, built here
  mcli rebuild grandpa         # build here, then switch grandpa
  mcli rebuild --dry --cores 4
  mcli rebuild-boot t480s
  mcli update
  mcli diag --save
  mcli list-gens
  mcli cleanup 3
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

# Parse zcli-style build options into the global NH_ARGS array.
NH_ARGS=()
parse_nh_args() {
    while [ $# -gt 0 ]; do
        case "$1" in
            --dry | -n)
                NH_ARGS+=(--dry)
                shift
                ;;
            --ask | -a)
                NH_ARGS+=(--ask)
                shift
                ;;
            --cores)
                if [ $# -lt 2 ] || ! [[ "${2}" =~ ^[0-9]+$ ]]; then
                    err "--cores requires a numeric argument"
                    exit 1
                fi
                NH_ARGS+=("--cores=${2}")
                shift 2
                ;;
            --verbose | -v)
                NH_ARGS+=(--verbose)
                shift
                ;;
            --no-nom | --no-rom)
                NH_ARGS+=(--no-rom)
                shift
                ;;
            --)
                shift
                NH_ARGS+=("$@")
                break
                ;;
            -*)
                warn "Unknown flag '$1' - passing through to nh"
                NH_ARGS+=("$1")
                shift
                ;;
            *)
                err "Unexpected argument: $1"
                exit 1
                ;;
        esac
    done
}

# Split "host [nh flags...]" arguments, defaulting host to this machine.
# Sets the globals PARSED_HOST and NH_ARGS (do not call in a subshell).
PARSED_HOST="${HOSTNAME}"
parse_host_and_nh_args() {
    PARSED_HOST="${HOSTNAME}"
    if [ $# -gt 0 ] && [[ "${1}" != -* ]]; then
        PARSED_HOST="$1"
        shift
    fi
    parse_nh_args "$@"
}

deploy() {
    local action="$1" host="$2"
    local -a base_args
    if [ "${host}" = "${HOSTNAME}" ]; then
        if [ "${action}" = "boot" ]; then
            info "Rebuilding NixOS for ${host} (boot only)..."
        else
            info "Rebuilding NixOS for ${host}..."
        fi
        nh os "${action}" "${FLAKE_DIR}" "${NH_ARGS[@]}"
        if [ "${action}" = "boot" ]; then
            ok "Rebuild-boot complete — restart to activate"
        else
            ok "Rebuild complete"
        fi
        return
    fi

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
    info "Building ${host} here and copying the result to ${target}..."
    base_args=(
        "${FLAKE_DIR}"
        --hostname "${host}"
        --target-host "${target}"
        --elevation-strategy passwordless
    )
    nh os "${action}" "${base_args[@]}" "${NH_ARGS[@]}"
    if [ "${action}" = "boot" ]; then
        ok "Rebuild-boot complete — restart ${host} to activate"
    else
        ok "Rebuild complete"
    fi
}

cmd_rebuild() {
    parse_host_and_nh_args "$@"
    deploy switch "${PARSED_HOST}"
}

cmd_rebuild_boot() {
    parse_host_and_nh_args "$@"
    deploy boot "${PARSED_HOST}"
}

cmd_update() {
    parse_host_and_nh_args "$@"
    local host="${PARSED_HOST}"
    info "Updating flake inputs..."
    pushd "${FLAKE_DIR}" > /dev/null
    # nixos-hardware and rust-overlay are gone from the flake entirely.
    nix flake update \
        nixpkgs home-manager nix-flatpak nix-index-database \
        zen-browser
    popd > /dev/null
    info "Rebuilding with updated inputs..."
    deploy switch "${host}"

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
        # Registry downloads (ghcr.io) time out often enough that retrying a
        # couple of times is worth it; keep the output in a log on failure.
        local log attempt rc=1
        log=$(mktemp -t flatpak-update.XXXXXX.log)
        for attempt in 1 2 3; do
            # The log stays user-owned on purpose, so redirect before sudo.
            # shellcheck disable=SC2024
            if sudo dbus-run-session -- flatpak update -y --noninteractive \
                > "${log}" 2>&1; then
                rc=0
                break
            fi
            if [ "${attempt}" -lt 3 ]; then
                warn "Flatpak update failed (attempt ${attempt}/3), retrying in 10s..."
                sleep 10
            fi
        done
        # Drop the session-bus chatter and the harmless teardown message.
        grep -viE 'dbus-daemon\[|A connection to the bus can.t be made' "${log}" || true
        if [ "${rc}" -eq 0 ]; then
            rm -f "${log}"
            ok "Flatpak update complete"
        else
            warn "Flatpak update failed after 3 attempts; log kept at ${log}"
        fi
    else
        warn "flatpak is not installed, skipping"
    fi
}

diag_report() {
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

cmd_diag() {
    case "${1:-}" in
        --save | -s)
            info "Saving diagnostic report to ${HOME}/diag.txt"
            diag_report | tee "${HOME}/diag.txt"
            ok "Diagnostic report saved to ${HOME}/diag.txt"
            ;;
        "")
            diag_report
            ;;
        *)
            err "usage: mcli diag [--save]"
            exit 1
            ;;
    esac
}

cmd_list_gens() {
    echo -e "${CYAN}=== System Generations ===${NC}"
    nix profile history --profile /nix/var/nix/profiles/system 2> /dev/null ||
        echo "Could not list system generations."
    echo ""
    echo -e "${CYAN}=== User Generations ===${NC}"
    nix-env --list-generations 2> /dev/null ||
        echo "Could not list user generations."
    local hm_profile="/nix/var/nix/profiles/per-user/${USER}/home-manager"
    if [ -e "${hm_profile}" ]; then
        echo ""
        echo -e "${CYAN}=== Home Manager Generations ===${NC}"
        nix profile history --profile "${hm_profile}" 2> /dev/null ||
            echo "Could not list Home Manager generations."
    fi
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

cmd_hosts() {
    local dir name
    for dir in "${FLAKE_DIR}"/hosts/*/; do
        name=$(basename "${dir}")
        [ "${name}" = "common" ] && continue
        if [ "${name}" = "${HOSTNAME}" ]; then
            echo "${name} (this machine)"
        else
            echo "${name}"
        fi
    done
}

case "${1:-help}" in
    rebuild)
        shift
        cmd_rebuild "$@"
        ;;
    rebuild-boot | boot)
        shift
        cmd_rebuild_boot "$@"
        ;;
    update)
        shift
        cmd_update "$@"
        ;;
    diag)
        shift
        cmd_diag "$@"
        ;;
    list-gens | gens)
        cmd_list_gens
        ;;
    cleanup)
        shift
        cmd_cleanup "${1:-1}"
        ;;
    trim) cmd_trim ;;
    hosts) cmd_hosts ;;
    help | -h | --help) usage ;;
    *)
        err "Unknown command: $1"
        usage
        exit 1
        ;;
esac
