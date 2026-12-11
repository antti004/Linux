#!/usr/bin/env bash
set -euo pipefail

echo "Version 1.7"

# --- Customize before running ---
DISK="/dev/sda"         # Target drive (e.g., /dev/sda or /dev/nvme0n1)
SWAP_SIZE="4G"          # Set to "0G" to skip swap partition
HOSTNAME="nxos-1"
USERNAME="kasutaja"
USER_PASSWORD='$6$8c4OTCP4J.orinfL$HVBOJ5LfTvVpwsrw19kn5E6OsLou1UhpBXo0C7SFlnH/th9CfSlsmRGBQ7QBoj69fW.SQX0A3cPQyRAlSYsOL0'
TIMEZONE="Europe/Tallinn"
# --------------------------------

if [ -d /sys/firmware/efi/efivars ]; then
  echo "UEFI mode detected. Use the UEFI script instead." >&2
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
    extraGroups = [ "wheel" "libvirtd" ];
    hashedPassword = "${USER_PASSWORD}";
  };

  environment.systemPackages = with pkgs; [
    git
    nano
    tmux
    podman-compose
  ];

  services.openssh.enable = true;
  services.openssh.settings.PasswordAuthentication = true;

  virtualisation.containers.enable = true;
  virtualisation.podman = {
    enable = true;
    # Create a docker alias for podman (drop-in CLI replacement)
    dockerCompat = true;
    # Required for containers under podman-compose to talk to each other
    defaultNetwork.settings.dns_enabled = true;
    autoPrune = {
      enable = true;
      flags = [ "--all" ];
    };
  };

  virtualisation.libvirtd = {
    enable = true;
    qemu.vhostUserPackages = with pkgs; [ virtiofsd ];
  };
  programs.virt-manager.enable = true;
  networking.firewall.trustedInterfaces = [ "virbr0" ];

  system.stateVersion = "26.11";
}
EOF

echo "+++ Validate configuration.nix syntax"
nix-instantiate --parse /mnt/etc/nixos/configuration.nix >/dev/null

echo "+++ Run nixos-install dry-run evaluation"
nixos-install --root /mnt --dry-run
echo "+++ Run nixos-install"
nixos-install --no-root-passwd

#nixos-enter --root /mnt -c "passwd ${USERNAME}"

echo "Install complete. Remove USB/ISO media and rebooting..."
reboot