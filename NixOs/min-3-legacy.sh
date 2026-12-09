#!/usr/bin/env bash
set -euo pipefail

DISK="/dev/sda"
USERNAME="nixos"
HOSTNAME="hyperv-nixos-gen1"

# 1. Partition disk using MBR (msdos) and a single bootable ext4 partition
parted -s "$DISK" mklabel msdos
parted -s "$DISK" mkpart primary ext4 1MiB 100%
parted -s "$DISK" set 1 boot on

# 2. Format and mount root
mkfs.ext4 -F -L nixos "${DISK}1"
mount /dev/disk/by-label/nixos /mnt

# 3. Generate hardware config and write Legacy BIOS GRUB configuration.nix
nixos-generate-config --root /mnt

cat <<EOF > /mnt/etc/nixos/configuration.nix
{ config, pkgs, ... }:

{
  imports = [ ./hardware-configuration.nix ];

  boot.loader.grub.enable = true;
  boot.loader.grub.device = "${DISK}";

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

# 4. Install NixOS and set password for the new user
nixos-install --no-root-passwd
echo "Set password for ${USERNAME}:"
nixos-enter --root /mnt -- passwd "$USERNAME"

echo "Done. Run 'reboot' and detach the ISO if needed."