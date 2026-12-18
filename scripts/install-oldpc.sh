#!/usr/bin/env bash
# Fresh-install oldpc from the NixOS live ISO (Legacy BIOS).
#
#   curl -fsSL https://raw.githubusercontent.com/mugdad1/mugdad-os/main/scripts/install-oldpc.sh \
#     | sudo bash -s -- --disk /dev/sda --yes
#
# or, from a clone:
#   sudo ~/mugdad-os/scripts/install-oldpc.sh [--disk /dev/sdX] [--yes]
#
# Without --disk it picks the biggest whole disk that is not on USB. It erases
# that disk (MBR + one ext4 partition), generates the real
# hardware-configuration.nix, points GRUB at the disk, and runs
# `nixos-install --flake …#oldpc`. Network is required; connect Wi-Fi first
# with nmcli (the oldpc ISO carries the AIC8800DC driver).
set -euo pipefail

REPO_URL=${REPO_URL:-https://github.com/mugdad1/mugdad-os.git}
HOST=${HOST:-oldpc}
USER_NAME=${USER_NAME:-mugdad}
ROOT=${ROOT:-/mnt}
REPO_DIR=${REPO_DIR:-/root/mugdad-os}
DISK=${DISK:-}
ASSUME_YES=${ASSUME_YES:-0}

die() {
    echo "error: $*" >&2
    exit 1
}

# Read a line from the terminal even when the script itself came from a pipe.
ask() {
    local prompt=$1 answer
    if [[ -t 0 ]]; then
        read -rp "${prompt}" answer
    elif [[ -r /dev/tty ]]; then
        read -rp "${prompt}" answer < /dev/tty
    else
        die "no terminal to confirm on; pass --yes to run unattended"
    fi
    printf '%s' "${answer}"
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --disk)
            DISK=${2:?--disk needs a device}
            shift 2
            ;;
        --yes | -y)
            ASSUME_YES=1
            shift
            ;;
        -h | --help)
            sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *)
            die "unknown argument: $1"
            ;;
    esac
done

[[ ${EUID} -eq 0 ]] || die "run this as root"

# /dev/sda -> /dev/sda1, /dev/nvme0n1 -> /dev/nvme0n1p1.
partdev() {
    if [[ $1 =~ [0-9]$ ]]; then
        echo "${1}p1"
    else
        echo "${1}1"
    fi
}

if [[ -z ${DISK} ]]; then
    mapfile -t disks < <(
        lsblk -bdno NAME,SIZE,TRAN,TYPE |
            awk '$4 == "disk" && $3 != "usb" {print $2, "/dev/" $1}' |
            sort -rn |
            awk '{print $2}'
    )
    ((${#disks[@]} == 1)) || die "found ${#disks[@]} non-USB disks; pass --disk /dev/sdX"
    DISK=${disks[0]}
fi

[[ -b ${DISK} ]] || die "${DISK} is not a block device"
[[ $(lsblk -dno TRAN "${DISK}" | tr -d ' ') != usb ]] || die "${DISK} is a USB disk; refusing"
if lsblk -no FSTYPE "${DISK}" | grep -qx iso9660; then
    die "${DISK} holds the live ISO; pick the internal disk"
fi

echo "=== disks ==="
lsblk -o NAME,SIZE,TRAN,FSTYPE,MOUNTPOINTS,MODEL
echo
echo "Target disk: ${DISK} ($(lsblk -dno SIZE,MODEL "${DISK}"))"
echo "Legacy BIOS: MBR partition table, GRUB on the MBR. THIS ERASES THE DISK."
if [[ ${ASSUME_YES} != 1 ]]; then
    [[ $(ask 'Type YES to continue: ') == YES ]] || die "aborted"
fi

if ! ping -c1 -W3 1.1.1.1 > /dev/null 2>&1; then
    die "no network — connect first: nmcli device wifi connect \"SSID\" password \"PASS\""
fi

PART=$(partdev "${DISK}")

# Unmount anything currently on this disk, then wipe every signature.
while IFS= read -r mp; do
    if [[ -n ${mp} ]]; then umount -R "${mp}" 2> /dev/null || true; fi
done < <(lsblk -lnpo MOUNTPOINT "${DISK}" 2> /dev/null)
swapoff -a 2> /dev/null || true
wipefs -a "${DISK}"

parted -s "${DISK}" -- mklabel msdos
parted -s "${DISK}" -- mkpart primary 1MiB 100%
parted -s "${DISK}" -- set 1 boot on
partprobe "${DISK}" 2> /dev/null || blockdev --rereadpt "${DISK}" 2> /dev/null || true
udevadm settle 2> /dev/null || true
for _ in {1..10}; do
    [[ -b ${PART} ]] && break
    sleep 1
done
[[ -b ${PART} ]] || die "partition ${PART} did not appear"

mkfs.ext4 -F -L nixos "${PART}"
blkid "${PART}" | grep -q 'TYPE="ext4"' || die "mkfs.ext4 did not produce ext4 on ${PART}"

mount -t ext4 "${PART}" "${ROOT}"
mountpoint -q "${ROOT}" || die "mount ${PART} ${ROOT} failed"

nixos-generate-config --root "${ROOT}"

if [[ ! -d ${REPO_DIR}/.git ]]; then
    git clone --depth 1 "${REPO_URL}" "${REPO_DIR}"
fi
cp "${ROOT}/etc/nixos/hardware-configuration.nix" \
    "${REPO_DIR}/hosts/${HOST}/hardware-configuration.nix"
sed -i -E "s#device = \"/dev/[^\"]+\";#device = \"${DISK}\";#" \
    "${REPO_DIR}/hosts/${HOST}/default.nix"

# --no-root-password keeps nixos-install non-interactive; the desktop user
# gets a password below instead.
nixos-install --flake "${REPO_DIR}#${HOST}" --root "${ROOT}" --no-root-password

echo
if [[ -t 0 || -r /dev/tty ]]; then
    echo "Set a login password for ${USER_NAME}:"
    if [[ -t 0 ]]; then
        nixos-enter --root "${ROOT}" -c "passwd ${USER_NAME}" || true
    else
        nixos-enter --root "${ROOT}" -c "passwd ${USER_NAME}" < /dev/tty || true
    fi
else
    echo "Set a password before first login:"
    echo "  nixos-enter --root ${ROOT} -c 'passwd ${USER_NAME}'"
fi

sync
echo
echo "Installed. Remove the USB and run: reboot"
