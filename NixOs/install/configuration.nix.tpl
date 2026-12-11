{ config, pkgs, ... }:

{
  imports = [ ./hardware-configuration.nix ];

  boot.loader.grub.enable = true;
  boot.loader.grub.device = "${DISK}";

  networking.hostName = "${HOSTNAME}";
  networking.networkmanager.enable = true;

  time.timeZone = "${TIMEZONE}";

    i18n.defaultLocale = "et_EE.UTF-8";

    console = {
        font = "Lat2-Terminus16";
        keyMap = "et";
        useXkbConfig = true; # use xkb.options in tty.
    };

    # Enable the X11 windowing system.
    # services.xserver.enable = true;

  users.users.${USERNAME} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "libvirtd" "networkmanager"];
    hashedPassword = "${USER_PASSWORD}";
  };

  environment.systemPackages = with pkgs; [
    git
    tree
    nano
    tmux
    htop
    podman-compose
  ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  
  services.openssh.enable = true;
  services.openssh.settings.PermitRootLogin = "no";
  services.openssh.settings.PasswordAuthentication = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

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