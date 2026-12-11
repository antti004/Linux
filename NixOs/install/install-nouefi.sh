#!/usr/bin/env bash
set -euo pipefail

echo "Version 1.10"

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_FILE="${SCRIPT_DIR}/configuration.nix.tpl"

# --- Customize before running ---
DISK="/dev/sda"         # Target drive (e.g., /dev/sda or /dev/nvme0n1)
SWAP_SIZE="4G"          # Set to "0G" to skip swap partition
HOSTNAME="nxos-1"
USERNAME="kasutaja"
USER_PASSWORD="$(<hash.txt)"
TIMEZONE="Europe/Tallinn"
# --------------------------------

if [ -d /sys/firmware/efi/efivars ]; then
  echo "UEFI mode detected. Use the UEFI script instead." >&2
  exit 1
fi

if [ ! -r "$TEMPLATE_FILE" ]; then
  echo "Error: Template file not found or unreadable: ${TEMPLATE_FILE}" >&2
  exit 1
fi

## Disable confirmation
#read -r -p "This will WIPE ${DISK}. Type 'YES' to continue: " confirm
#if [ "$confirm" != "YES" ]; then
#  echo "Aborted."
#  exit 1
#fi

if mountpoint -q /mnt; then
  umount -R /mnt
fi

# Partition MBR/msdos: optional swap, remainder for root
parted -s "$DISK" mklabel msdos

if [ "$SWAP_SIZE" != "0G" ]; then
  SWAP_END_MIB="$((1 + ${SWAP_SIZE%G} * 1024))"
  parted -s "$DISK" mkpart primary linux-swap 1MiB "${SWAP_END_MIB}MiB"
  parted -s "$DISK" mkpart primary ext4 "${SWAP_END_MIB}MiB" 100%
  parted -s "$DISK" set 2 boot on
else
  parted -s "$DISK" mkpart primary ext4 1MiB 100%
  parted -s "$DISK" set 1 boot on
fi

partprobe "$DISK" || true

# Handle partition naming (/dev/nvme0n1p1 vs /dev/sda1)
if [[ "$DISK" == *"nvme"* ]] || [[ "$DISK" == *"mmcblk"* ]]; then
  PART_SEP="p"
else
  PART_SEP=""
fi

if [ "$SWAP_SIZE" != "0G" ]; then
  SWAP_PART="${DISK}${PART_SEP}1"
  ROOT_PART="${DISK}${PART_SEP}2"
else
  SWAP_PART=""
  ROOT_PART="${DISK}${PART_SEP}1"
fi

echo "+++ Execute wipefs"
wipefs -a "$ROOT_PART" ${SWAP_PART:+"$SWAP_PART"}
mkfs.ext4 -L NIXROOT "$ROOT_PART"

if [ -n "$SWAP_PART" ]; then
  echo "+++ Make swap"
  mkswap -L NIXSWAP "$SWAP_PART"
  swapon "$SWAP_PART"
fi

echo "+++ Disk partition done. Waiting for /dev/disk/by-label/NIXROOT"
for attempt in {1..5}; do
  if [ -e /dev/disk/by-label/NIXROOT ]; then
    break
  fi
  if [ "$attempt" -eq 5 ]; then
    echo "Error: /dev/disk/by-label/NIXROOT does not exist." >&2
    exit 1
  fi
  sleep 2
done

echo "+++ NIXROOT found. Mounting to /mnt"
mount /dev/disk/by-label/NIXROOT /mnt

echo "+++ Generate hardware configuration"
nixos-generate-config --root /mnt

echo "+++ Render configuration.nix from template"
export DISK HOSTNAME USERNAME USER_PASSWORD TIMEZONE TEMPLATE_FILE
RENDER_CMD="envsubst '\${DISK} \${HOSTNAME} \${USERNAME} \${USER_PASSWORD} \${TIMEZONE}' < \"\$TEMPLATE_FILE\" > /mnt/etc/nixos/configuration.nix"

if command -v envsubst >/dev/null 2>&1; then
  eval "$RENDER_CMD"
else
  echo "envsubst not found; fetching gettext via nix-shell..."
  nix-shell -p gettext --run "$RENDER_CMD"
fi


echo "+++ Validate configuration.nix syntax"
nix-instantiate --parse /mnt/etc/nixos/configuration.nix >/dev/null

echo "+++ Dry-run evaluation and build plan"
nix-build '<nixpkgs/nixos>' -A system -I nixos-config=/mnt/etc/nixos/configuration.nix --no-out-link --dry-run

echo "+++ Run nixos-install"
nixos-install --no-root-passwd

echo "Install complete. Remove USB/ISO media and rebooting..."
reboot