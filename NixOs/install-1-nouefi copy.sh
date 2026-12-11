#!/usr/bin/env bash
set -euo pipefail

# --- Customize before running ---
DISK="/dev/sda"         # Target drive (e.g., /dev/sda or /dev/nvme0n1)
SWAP_SIZE="4G"          # Set to "0G" to skip swap partition
HOSTNAME="nixos-min"
USERNAME="admin"
TIMEZONE="Europe/Tallinn"
# --------------------------------

if [ -d /sys/firmware/efi/efivars ]; then
  echo "UEFI mode detected. Use the UEFI script instead." >&2
  exit 1
fi

read -r -p "This will WIPE ${DISK}. Type 'YES' to continue: " confirm
if [ "$confirm" != "YES" ]; then
  echo "Aborted."
  exit 1
fi

# Partition MBR/msdos: optional swap, remainder for root
parted -s "$DISK" mklabel msdos

if [ "$SWAP_SIZE" != "0G" ]; then
  parted -s "$DISK" mkpart primary linux-swap 1MiB "$((1 + ${SWAP_SIZE%G} * 1024))MiB"
  parted -s "$DISK" mkpart primary ext4 "$((1 + ${SWAP_SIZE%G} * 1024))MiB" 100%
  parted -s "$DISK" set 2 boot on
else
  parted -s "$DISK" mkpart primary ext4 1MiB 100%
  parted -s "$DISK" set 1 boot on
fi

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

wipefs -a "$ROOT_PART" ${SWAP_PART:+"$SWAP_PART"}
mkfs.ext4 -L NIXROOT "$ROOT_PART"

if [ -n "$SWAP_PART" ]; then
  mkswap -L NIXSWAP "$SWAP_PART"
  swapon "$SWAP_PART"
fi

mount /dev/disk/by-label/NIXROOT /mnt

nixos-generate-config --root /mnt

cat > /mnt/etc/nixos/configuration.nix <<EOF
{ config, pkgs, ... }:

{
  imports = [ ./hardware-configuration.nix ];

  boot.loader.grub.enable = true;
  boot.loader.grub.device = "${DISK}";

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