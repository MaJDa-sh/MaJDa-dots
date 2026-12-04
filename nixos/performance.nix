# Keeps the desktop responsive when many worktrees run tests, lints and typechecks at once.
{ config, lib, pkgs, ... }:

let
  host = import ./host.nix;

  # `dev <command>` runs a command inside dev.slice: capped memory, lower CPU/IO weight
  # than the desktop. Start worktree tmux servers / agents through it:
  #   dev tmux new -s work      dev claude      dev yarn test
  dev = pkgs.writeShellScriptBin "dev" ''
    export PRE_PUSH_SERIAL=1
    if [ $# -eq 0 ]; then set -- "''${SHELL:-bash}"; fi
    exec ${pkgs.systemd}/bin/systemd-run --user --scope --quiet --collect \
      --slice=dev.slice -- "$@"
  '';
in
{
  # ---- Swap -------------------------------------------------------------------
  # NVMe drives can swap names between boots (nvme0 <-> nvme1), so a generated
  # /dev/nvme0n1p2 entry may point at the wrong partition. install.sh records the
  # swap partition's UUID in host.nix; without one, hardware-configuration.nix wins.
  swapDevices = lib.mkIf ((host.swapUuid or null) != null) (lib.mkForce [
    { device = "/dev/disk/by-uuid/${host.swapUuid}"; priority = 10; }
  ]);

  # Compressed swap in RAM, used before the disk swap.
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
    priority = 100;
  };

  # Recommended values for zram-backed swap.
  boot.kernel.sysctl = {
    "vm.swappiness" = 180;
    "vm.page-cluster" = 0;
    "vm.watermark_boost_factor" = 0;
    "vm.watermark_scale_factor" = 125;
  };

  # ---- Kill a runaway process before the system locks up -----------------------
  # Per-process, because the whole desktop lives in one session scope (systemd-oomd
  # would kill the entire session). Acts when free RAM < 5% AND free swap < 40%,
  # i.e. once zram is full, before the disk swap starts thrashing.
  services.earlyoom = {
    enable = true;
    freeMemThreshold = 5;
    freeMemKillThreshold = 2;
    freeSwapThreshold = 40;
    freeSwapKillThreshold = 20;
    enableNotifications = true;
    extraArgs = [
      "--prefer" "^(tsc|tsgo|node|vitest|oxlint|tsgolint|turbo|esbuild|java|query-engine.*)$"
      "--avoid" "^(Hyprland|\\.Hyprland-wrapp|Xwayland|waybar|kitty|foot|tmux.*|ly|pipewire.*|wireplumber|sshd|systemd.*|dbus.*|nvim|dunst|\\.claude-wrapped|claude)$"
    ];
  };

  # ---- dev.slice: a fenced-off area for development workloads ------------------
  # MemoryHigh throttles and reclaims; at MemoryMax the kernel OOM-kills inside the
  # slice only, so the desktop survives. Percentages of physical RAM, so the same
  # file fits any machine (on 32 GB: ~20G / 24G).
  systemd.user.slices.dev = {
    description = "Development workloads (worktrees, tests, lints, agents)";
    sliceConfig = {
      MemoryHigh = "62%";
      MemoryMax = "75%";
      MemorySwapMax = "8G";
      CPUWeight = 40;
      IOWeight = 40;
    };
  };

  # Agent sessions started from Slack (arke) run in dev.slice, pushes run their
  # checks one after another. Drop-in only: ~/.config/systemd/user/arke.service stays as is.
  systemd.user.units."arke.service" = {
    overrideStrategy = "asDropin";
    text = ''
      [Service]
      Slice=dev.slice
      Environment=PRE_PUSH_SERIAL=1
    '';
  };

  environment.systemPackages = [ dev ];

  # ---- Nix daemon -------------------------------------------------------------
  # Rebuilds yield CPU/disk to interactive work instead of freezing it.
  nix.daemonCPUSchedPolicy = "batch";
  nix.daemonIOSchedClass = "idle";

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };
  nix.optimise = {
    automatic = true;
    dates = [ "weekly" ];
  };

  # ---- Disk housekeeping ------------------------------------------------------
  virtualisation.docker.autoPrune = {
    enable = true;
    dates = "weekly";
    # Unused images, build cache and containers stopped for over a week. Volumes are kept.
    flags = [ "--all" "--filter" "until=168h" ];
  };

  services.journald.extraConfig = ''
    SystemMaxUse=1G
  '';

  boot.tmp.cleanOnBoot = true;
}
