#!/usr/bin/env bash
# Fresh-install oldpc from the NixOS live ISO (Legacy BIOS).
#
#   curl -fsSL https://raw.githubusercontent.com/mugdad1/mugdad-os/main/scripts/install-oldpc.sh | sudo bash
#
# or, after cloning:
#   sudo ~/mugdad-os/scripts/install-oldpc.sh [--disk /dev/sdX] [--yes]
#
# It finds the only non-USB disk by default, erases it (MBR + one ext4
# partition), generates the real hardware-configuration.nix, points GRUB at
# that disk, and runs `nixos-install --flake …#oldpc`. Network is required
# (connect Wi-Fi with nmcli first; the oldpc ISO carries the AIC driver).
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
      sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

[[ ${EUID} -eq 0 ]] || die "run this as root"

# Partition suffix: /dev/sda -> /dev/sda1, /dev/nvme0n1 -> /dev/nvme0n1p1.
partdev() {
  if [[ $1 =~ [0-9]$ ]]; then
    echo "${1}p1"
  else
    echo "${1}1"
  fi
}

if [[ -z ${DISK} ]]; then
  # Biggest whole disk that is not on USB (the live medium is on USB).
  DISK=$(
    lsblk -bdno NAME,SIZE,TRAN,TYPE |
      awk '$4 == "disk" && $3 != "usb" {print $2, "/dev/" $1}' |
      sort -rn |
      head -n1 |
      awk '{print $2}'
  )
fi

[[ -n ${DISK} ]] || die "no internal disk found; pass --disk /dev/sdX"
[[ -b ${DISK} ]] || die "${DISK} is not a block device"
[[ $(lsblk -dno TRAN "${DISK}" | tr -d ' ') != usb ]] || die "${DISK} is a USB disk; refusing"

echo "Target disk: ${DISK} ($(lsblk -dno SIZE,MODEL "${DISK}"))"
echo "Legacy BIOS: MBR partition table, GRUB on the MBR. THIS ERASES THE DISK."
if [[ ${ASSUME_YES} != 1 ]]; then
  read -rp 'Type YES to continue: ' answer
  [[ ${answer} == YES ]] || die "aborted"
fi

if ! ping -c1 -W3 1.1.1.1 >/dev/null 2>&1; then
  die "no network — connect first: nmcli device wifi connect \"SSID\" password \"PASS\""
fi

umount -R "${ROOT}" 2>/dev/null || true
swapoff -a 2>/dev/null || true
wipefs -a "${DISK}"
parted -s "${DISK}" -- mklabel msdos
parted -s "${DISK}" -- mkpart primary 1MiB 100%
parted -s "${DISK}" -- set 1 boot on
partprobe "${DISK}" 2>/dev/null || true
udevadm settle 2>/dev/null || true
sleep 2
mkfs.ext4 -F -L nixos "$(partdev "${DISK}")"
mount "$(partdev "${DISK}")" "${ROOT}"

nixos-generate-config --root "${ROOT}"

if [[ ! -d ${REPO_DIR}/.git ]]; then
  git clone --depth 1 "${REPO_URL}" "${REPO_DIR}"
fi
cp "${ROOT}/etc/nixos/hardware-configuration.nix" \
  "${REPO_DIR}/hosts/${HOST}/hardware-configuration.nix"
sed -i -E "s#device = \"/dev/[^\"]+\";#device = \"${DISK}\";#" \
  "${REPO_DIR}/hosts/${HOST}/default.nix"

nixos-install --flake "${REPO_DIR}#${HOST}" --root "${ROOT}"

# A desktop needs a login password; the fleet config only sets up the account.
if [[ -t 0 ]]; then
  echo
  echo "Set a login password for ${USER_NAME}:"
  nixos-enter --root "${ROOT}" -c "passwd ${USER_NAME}" || true
fi

echo
echo "Installed. Remove the USB and run: reboot"
