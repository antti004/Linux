{ config, pkgs, ... }:

{
  imports = [ ./hardware-configuration.nix ];

  boot.loader.grub.enable = true;
  boot.loader.grub.device = "/dev/sda";

  networking.hostName = "nxos-1";
  networking.networkmanager.enable = true;

  time.timeZone = "Europe/Tallinn";

  users.users.nixos = {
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