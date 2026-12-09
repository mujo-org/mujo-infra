# Relay operated by the Mujo team itself, Oracle Cloud eu-amsterdam-1.
{
  pkgs,
  mujo-mq,
  ...
}:
{
  imports = [
    ./hardware.nix
    ./disko.nix
  ];

  networking.hostName = "relay-ams1";
  networking.useNetworkd = true;

  # Removable path: the firmware's boot entries still point at the old image.
  boot.loader.grub = {
    efiSupport = true;
    efiInstallAsRemovable = true;
    device = "nodev";
  };

  services.mujo-smp = {
    enable = true;
    package = mujo-mq;
    fqdn = "smp1.mujo.chat";
  };
  services.mujo-xftp = {
    enable = true;
    package = mujo-mq;
    fqdn = "xftp1.mujo.chat";
  };

  users.mutableUsers = false;
  users.users.admin = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keyFiles = [ ./admin-keys.pub ];
  };
  security.sudo.wheelNeedsPassword = false;

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowUsers = [ "admin" ];
    };
  };
  services.fail2ban.enable = true;

  # Logs may carry connection metadata; keep them short.
  services.journald.settings.Journal.MaxRetentionSec = "7day";

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  # git: nixos-rebuild on the host fetches mujo-mq with its submodules
  environment.systemPackages = [
    pkgs.crudini
    pkgs.fastfetch
    pkgs.git
  ];

  system.stateVersion = "26.11";
}
