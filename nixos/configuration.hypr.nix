# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, lib, pkgs, ... }:

let
  unstable = import (builtins.fetchTarball "https://github.com/NixOS/nixpkgs/archive/nixos-unstable.tar.gz") {
    config = config.nixpkgs.config;
  };

in

{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
    ];

  # Use the GRUB 2 boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.grub.enable = false;
  boot.loader.grub.efiSupport = true;

  boot.loader.efi.efiSysMountPoint = "/boot";

  boot.loader.systemd-boot.configurationLimit = 3;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.grub.devices = [ "nodev" ];
  # boot.loader.grub.efiInstallAsRemovable = true;
  # boot.loader.efi.efiSysMountPoint = "/boot/efi";
  # Define on which hard drive you want to install Grub.
  # boot.loader.grub.device = "/dev/sda"; # or "nodev" for efi only

  nixpkgs.config.allowUnfree = true; 
  # networking.hostName = "nixos"; # Define your hostname.

  # Configure network connections interactively with nmcli or nmtui.
  networking.networkmanager.enable = true;
  # networking.firewall.allowedTCPPorts = [ 8081 19000 19001 19002 ];
  # networking.firewall.enable = false;

  programs.nix-ld.enable = true;

  nix.settings.trusted-users = [ "root" "kacper" ];

  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;
  services.blueman.enable = true;

  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc
    zlib
    openssl
  ];

  powerManagement.cpuFreqGovernor = "performance";

  # Set your time zone.
  time.timeZone = "Europe/Warsaw";

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Select internationalisation properties.
  # i18n.defaultLocale = "en_US.UTF-8";
  # console = {
  #   font = "Lat2-Terminus16";
  #   keyMap = "us";
  #   useXkbConfig = true; # use xkb.options in tty.
  # };

  # Enable the X11 windowing system.
  services.xserver.enable = true;


  # Configure keymap in X11
  # services.xserver.xkb.layout = "us";
  # services.xserver.xkb.options = "eurosign:e,caps:escape";

  # Enable CUPS to print documents.
  # services.printing.enable = true;

  # Enable sound.
  # services.pulseaudio.enable = true;
  # OR
  services.pipewire = {
    enable = true;
    pulse.enable = true;
  };

  services.displayManager.sddm.enable = false;
  services.displayManager.ly.enable = true;
  services.displayManager.sddm.wayland.enable = true;



  # Enable touchpad support (enabled default in most desktopManager).
  # services.libinput.enable = true;


  programs.fish.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.kacper = {
    isNormalUser = true;
    shell = pkgs.fish;
    extraGroups = [ "wheel" "networkManager" "video" "audio" ];
    packages = with pkgs; [
      tree
    ];
  };

fonts = {
  enableDefaultPackages = true;
  packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    nerd-fonts.symbols-only
  ];
};

  programs.hyprland.enable = true;

  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
   environment.systemPackages = with pkgs; [
     vim
     wget

     hyprland
     waybar
     kitty
     rofi

     firefox
     git
     wget

     grim
     slurp
     wl-clipboard
     brightnessctl
     playerctl
     dunst
     pavucontrol
     networkmanagerapplet

     nerd-fonts.jetbrains-mono

     hyprpaper

     fish
     foot

     bibata-cursors
     htop
     lazygit
     unstable.neovim

     asdf-vm

     slack
     unstable.devenv
     fastfetch
     fzf

     claude-code

     qwen-code
     signal-desktop

     unstable.gemini-cli

     python315
   ];

  system.stateVersion = "25.11";

}
