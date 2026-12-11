#!/usr/bin/env bash
set -euo pipefail

# --- Customize before running ---
DISK="/dev/nvme0n1"     # e.g., /dev/sda or /dev/nvme0n1
SWAP_SIZE="4G"          # Set to "0G" to skip swap partition
HOSTNAME="nixos-min"
USERNAME="admin"
TIMEZONE="Europe/Tallinn"
# --------------------------------

if [ ! -d /sys/firmware/efi/efivars ]; then
  echo "UEFI mode not detected. This script expects a UEFI system." >&2
  exit 1
fi

read -r -p "This will WIPE ${DISK}. Type 'YES' to continue: " confirm
if [ "$confirm" != "YES" ]; then
  echo "Aborted."
  exit 1
fi

# Partition GPT: EFI (512M), optional swap, remainder for root
parted -s "$DISK" mklabel gpt
parted -s "$DISK" mkpart ESP fat32 1MiB 513MiB
parted -s "$DISK" set 1 esp on

if [ "$SWAP_SIZE" != "0G" ]; then
  parted -s "$DISK" mkpart primary linux-swap 513MiB "calc_end" 2>/dev/null || true
  # Compute end sector cleanly using parted/numfmt or sizes
  parted -s "$DISK" rm 2 2>/dev/null || true
  parted -s "$DISK" mkpart primary linux-swap 513MiB "$((513 + ${SWAP_SIZE%G} * 1024))MiB"
  parted -s "$DISK" mkpart primary ext4 "$((513 + ${SWAP_SIZE%G} * 1024))MiB" 100%
else
  parted -s "$DISK" mkpart primary ext4 513MiB 100%
fi

# Handle partition naming (/dev/nvme0n1p1 vs /dev/sda1)
if [[ "$DISK" == *"nvme"* ]] || [[ "$DISK" == *"mmcblk"* ]]; then
  PART_SEP="p"
else
  PART_SEP=""
fi

EFI_PART="${DISK}${PART_SEP}1"
if [ "$SWAP_SIZE" != "0G" ]; then
  SWAP_PART="${DISK}${PART_SEP}2"
  ROOT_PART="${DISK}${PART_SEP}3"
else
  SWAP_PART=""
  ROOT_PART="${DISK}${PART_SEP}2"
fi

wipefs -a "$EFI_PART" "$ROOT_PART" ${SWAP_PART:+"$SWAP_PART"}
mkfs.fat -F 32 -n NIXBOOT "$EFI_PART"
mkfs.ext4 -L NIXROOT "$ROOT_PART"

if [ -n "$SWAP_PART" ]; then
  mkswap -L NIXSWAP "$SWAP_PART"
  swapon "$SWAP_PART"
fi

mount /dev/disk/by-label/NIXROOT /mnt
mkdir -p /mnt/boot
mount -o umask=0077 /dev/disk/by-label/NIXBOOT /mnt/boot

nixos-generate-config --root /mnt

cat > /mnt/etc/nixos/configuration.nix <<EOF
{ config, pkgs, ... }:

{
  imports = [ ./hardware-configuration.nix ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "${HOSTNAME}";
  networking.networkmanager.enable = true;

  time.timeZone = "${TIMEZONE}";

  users.users.${USERNAME} = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
  };

  environment.systemPackages = with pkgs; [
    git
    nano
    tmux
  ];

  services.openssh.enable = true;

  system.stateVersion = "26.11";
}
EOF

nixos-install --no-root-passwd
nixos-enter --root /mnt -c "passwd ${USERNAME}"

echo "Install complete. Remove USB/ISO media and run: reboot"