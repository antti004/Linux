# You need to establish a working internet connection first.
# If you use VM, check if the guest is running on EFI
# Check using:
#  [ -d /sys/firmware/efi/efivars ] && echo "UEFI" || echo "Legacy"

# Switch user to root
sudo su
cd 

# Adjust keyboard keys, if needed
loadkeys fr

# Create EFI disk and partition
cfdisk # or fdisk

## Create a 512M to 4G (1G recommended) of volume and set disk type to EFI system
## Create a 512M (ideally 2x RAM) volume and set disk type to swap
## Create the rest of the volume as Linux system
## Note which disk belongs to who, in this example:
## - /sda1 -> EFI Boot
## - /sda2 -> Swap
## - /sda3 -> NixOS
## Write to disk and quit

# Configure file system
## Boot
mkfs.fat -F 32 /dev/sda1
fatlabel /dev/sda1 NIXBOOT
## Swap
mkswap -L swap /dev/sda2
## NixOS
mkfs.ext3 -L NIXROOT /dev/sda3

# Mount everything
mount /dev/disk/by-label/NIXROOT /mnt
mkdir -p /mnt/boot
mount /dev/disk/by-label/NIXBOOT /mnt/boot -o umask=0077
swapon /dev/sda2

# Check
lsblk

# Initiate NixOS default config
nixos-generate-config --root /mnt

# Enable flake 
nano /mnt/etc/nixos/configuration.nix
## Add the following line
##  nix.settings.experimental-features = [ "nix-command" "flakes" ];
## Allow unfree
##  nixpkgs.config.allowUnfree = true;
## Networking
##  networking.hostName = "vm";
##  networking.networkmanager.enable = true;
## Configure timezone, and other localization if necessary
##  time.timeZone = "Asia/Jakarta"
## Define keyboard layout 
##  services.xserver.xkb.layout = "us";
## Define user
##  users.users.alice = {
##    isNormalUser = true;
##    initialPassword = "pw123";
##    extraGroups = [ "wheel" ]; # Enable ‘sudo’ for the user.
##    packages = with pkgs; [
##      bind
##      wget
##      git
##    ];
##  };
## Enable OpenSSH Daemon
##  services.openssh.enable = true;

## Optional, vmware guest
##  virtualisation.vmware.guest.enable = true;

# Build NixOS configuration
nixos-install

# You will be prompted to change root password, insert anything but empty
# Once finished do reboot
reboot

# Troubleshoot

## Random seed file '/boot/loader/...' is world accessible, which is a security hole
## https://discourse.nixos.org/t/security-warning-when-installing-nixos-23-11/37636