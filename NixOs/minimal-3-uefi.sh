#!/usr/bin/env bash
set -euo pipefail

DISK="/dev/sda"
USERNAME="nixos"
HOSTNAME="hyperv-nixos"

# 1. Verify UEFI mode
if [ ! -d /sys/firmware/efi/efivars ]; then
  echo "System is not booted in UEFI mode. Enable Secure Boot / Generation 2 UEFI in Hyper-V." >&2
  exit 1
fi

# 2. Partition disk: 512 MiB EFI partition + rest for root
parted -s "$DISK" mklabel gpt
parted -s "$DISK" mkpart ESP fat32 1MiB 513MiB
parted -s "$DISK" set 1 esp on
parted -s "$DISK" mkpart primary ext4 513MiB 100%

# 3. Format and mount
mkfs.fat -F 32 -n boot "${DISK}1"
mkfs.ext4 -F -L nixos "${DISK}2"

mount /dev/disk/by-label/nixos /mnt
mkdir -p /mnt/boot
mount /dev/disk/by-label/boot /mnt/boot

# 4. Generate hardware config and write a minimal configuration.nix
nixos-generate-config --root /mnt

cat <<EOF > /mnt/etc/nixos/configuration.nix
{ config, pkgs, ... }:

{
  imports = [ ./hardware-configuration.nix ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "${HOSTNAME}";
  networking.networkmanager.enable = true;

  services.openssh.enable = true;
  services.openssh.settings.PermitRootLogin = "no";

  users.users.${USERNAME} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" ];
  };

  environment.systemPackages = with pkgs; [
    vim
    git
    curl
  ];

  system.stateVersion = "25.05";
}
EOF

# 5. Install NixOS and set password for the new user
nixos-install --no-root-passwd
echo "Set password for ${USERNAME}:"
nixos-enter --root /mnt -- passwd "$USERNAME"

echo "Done. Run 'reboot' and detach the ISO if needed."