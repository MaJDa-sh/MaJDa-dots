# NixOS configuration for the Hyprland setup.
#
# Everything that differs between machines (user name, boot loader, GPU, swap,
# SSH keys, laptop vs desktop) lives in ./host.nix, which install.sh generates
# from the running system and never overwrites. hardware-configuration.nix is
# also per machine and is never copied from this repo.

{ config, lib, pkgs, ... }:

let
  host = import ./host.nix;

  unstable = import (builtins.fetchTarball "https://github.com/NixOS/nixpkgs/archive/nixos-unstable.tar.gz") {
    config = config.nixpkgs.config;
  };
  nixpkgs2511 = import (builtins.fetchTarball
    "https://github.com/NixOS/nixpkgs/archive/nixos-25.11.tar.gz") {
      config = config.nixpkgs.config;
  };
  gdk = pkgs.google-cloud-sdk.withExtraComponents( with pkgs.google-cloud-sdk.components; [
    gke-gcloud-auth-plugin
  ]);

  nvidia = host.nvidia or { enable = false; };
in

{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
      ./lazyflakes.nix
      ./performance.nix
    ];

  networking.hostName = host.hostName;

  services.tailscale.enable = true;
#services.openssh = {
#  enable = true;
#  openFirewall = false;
#  settings = {
#    PasswordAuthentication = false;
#    KbdInteractiveAuthentication = false;
#    PermitRootLogin = "no";
#    AllowUsers = [ host.user ];
#    MaxAuthTries = 3;
#    PerSourcePenalties = "crash:3600s authfail:3600s max:86400s";
#  };
#};
services.openssh = {
  enable = true;
};

xdg.mime = {
  enable = true;
  defaultApplications = {
    "text/html" = "firefox.desktop";
    "x-scheme-handler/http" = "firefox.desktop";
    "x-scheme-handler/https" = "firefox.desktop";
    "x-scheme-handler/about" = "firefox.desktop";
    "x-scheme-handler/unknown" = "firefox.desktop";
  };
};


networking.firewall = {
  enable = true;
  trustedInterfaces = [ "tailscale0" ];
};

  # ---- Boot loader (EFI vs legacy BIOS is detected by install.sh) -------------
  boot.loader = if host.efi then {
    systemd-boot.enable = true;
    systemd-boot.configurationLimit = 3;
    grub.enable = false;
    efi.canTouchEfiVariables = true;
    efi.efiSysMountPoint = host.efiSysMountPoint or "/boot";
  } else {
    grub.enable = true;
    grub.device = host.grubDevice;
    grub.configurationLimit = 3;
  };

  nixpkgs.config.allowUnfree = true;

  # Configure network connections interactively with nmcli or nmtui.
  networking.networkmanager.enable = true;
  # networking.firewall.allowedTCPPorts = [ 8081 19000 19001 19002 ];
  # networking.firewall.enable = false;

  programs.nix-ld.enable = true;

  nix.settings.trusted-users = [ "root" host.user ];

  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;
  services.blueman.enable = true;

  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc
    zlib
    openssl
  ];

  # Laptops save battery, desktops run flat out.
  powerManagement.cpuFreqGovernor = if host.laptop then "powersave" else "performance";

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

virtualisation.docker.enable = true;

hardware.graphics.enable = true;

  # ---- NVIDIA (only when install.sh found an NVIDIA GPU) ----------------------
  services.xserver.videoDrivers = lib.mkIf nvidia.enable [ "nvidia" ];

  hardware.nvidia = lib.mkIf nvidia.enable {
    # Open kernel modules need Turing (RTX 20xx / GTX 16xx) or newer.
    open = nvidia.open;
    modesetting.enable = true;

    # "stable", or a legacy branch such as "legacy_580" for Maxwell/Pascal.
    package = config.boot.kernelPackages.nvidiaPackages.${nvidia.package};

    # Hybrid graphics (iGPU + NVIDIA): render on the iGPU, offload on demand.
    prime = lib.mkIf (nvidia.prime or false) ({
      offload.enable = true;
      offload.enableOffloadCmd = true;
      nvidiaBusId = nvidia.nvidiaBusId;
    } // lib.optionalAttrs (nvidia ? intelBusId) {
      intelBusId = nvidia.intelBusId;
    } // lib.optionalAttrs (nvidia ? amdgpuBusId) {
      amdgpuBusId = nvidia.amdgpuBusId;
    });
  };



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
  users.users.${host.user} = {
    isNormalUser = true;
    shell = pkgs.fish;
    extraGroups = [ "wheel" "networkManager" "video" "audio" "docker" ];
    packages = with pkgs; [
      tree
    ];
    # Detected from /etc/ssh/authorized_keys.d by install.sh, stored in host.nix.
    openssh.authorizedKeys.keys = host.sshAuthorizedKeys or [ ];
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

     unstable.slack
     devenv
     fastfetch
     fzf

     unstable.claude-code

     unstable.signal-desktop
     unstable.spotify-player

     unstable.gemini-cli
     python315
     nautilus
     ripgrep
     pciutils
     mesa-demos
     vulkan-tools
     gdk
     tree-sitter
     gcc
     tmux
     libreoffice
     pipewire
     alsa-lib
     unstable.spotatui
     bluetui
     pulsemixer
     btop
     playerctl
     chromium
     gh
     gopls
     typescript-language-server
     unzip
     openssl
   ];

  # Set once at install time and never changed afterwards, so it is per machine.
  system.stateVersion = host.stateVersion;

}
