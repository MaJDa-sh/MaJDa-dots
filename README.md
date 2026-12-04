# minimal-dots

Minimal NixOS dotfiles with a focus on Vim-like motions and efficiency.

## Summary

This configuration is designed for users who prefer keyboard-centric workflows. It supports both **Hyprland** (modern, dynamic) and **Sway** (stable, lightweight) as tiling window managers. It uses **Neovim** as the primary editor and **Fish** as the shell. Most navigation and system interactions follow the `hjkl` paradigm.

## Important Applications

- **Window Managers:** [Hyprland](https://hyprland.org/) or [Sway](https://swaywm.org/)
- **Terminal:** [Foot](https://codeberg.org/dnkl/foot)
- **Shell:** [Fish](https://fishshell.com/)
- **Editor:** [Neovim](https://neovim.io/) (Custom configuration, plus the minimal `mvim`)
- **Application Launcher:** [Wofi](https://hg.sr.ht/~scoopta/wofi) / [Rofi](https://github.com/davatorium/rofi)
- **Status Bar:** [Waybar](https://github.com/Alexays/Waybar)
- **Notifications:** [Dunst](https://dunst-project.org/)
- **Wallpaper:** [Hyprpaper](https://github.com/hyprwm/hyprpaper) (Hyprland) / Native (Sway)
- **Screenshots:** [Grim](https://sr.ht/~emersion/grim/) & [Slurp](https://sr.ht/~emersion/slurp/)

## Key Bindings

The `SUPER` (Windows) key is the main modifier (`$mod`).

### System

- `SUPER + RETURN`: Open Terminal (Foot + Fish)
- `SUPER + Q`: Kill active window
- `SUPER + R`: Open Application Menu (Wofi)
- `SUPER + W`: Open Browser (Firefox)
- `SUPER + C`: Open Slack
- `SUPER + V`: Toggle Floating window
- `SUPER + D`: Toggle Fullscreen / Tabbed layout

### Navigation (Vim-like)

- `SUPER + H/J/K/L`: Move focus (Left/Down/Up/Right)
- `SUPER + SHIFT + H/J/K/L`: Move window position
- `SUPER + CTRL + H/L`: Switch workspace (Prev/Next)
- `SUPER + 1-0`: Switch to workspace 1-10
- `SUPER + SHIFT + 1-0`: Move window to workspace 1-10

### Screenshots

- `SUPER + S`: Select area and copy to clipboard
- `SUPER + SHIFT + S`: Capture full screen to `~/Pictures/screenshot-...`

## Installation

To install these dotfiles, run the provided installation script as your normal user:

```bash
./install.sh                 # asks for Hyprland or Sway
./install.sh --wm sway       # non-interactive
./install.sh --skip-nixos    # only ~/.config, leave /etc/nixos alone
./install.sh --print-host    # show what would be detected for this machine
```

The script will:

1. Prompt you to choose between **Hyprland** and **Sway** (or use `--wm`).
2. Copy wallpapers to `~/Pictures`.
3. Install common configurations (`dunst`, `fish`, `foot`, `nvim`, `mvim`) to `~/.config/`.
4. Install the selected WM's configuration and **Waybar** for it.
5. Back up each replaced config with a `.bak` suffix.
6. On NixOS, install the configuration to `/etc/nixos` (requires `sudo`) and print how to apply it.

### What stays per machine

Some settings only make sense on one machine, so they are never copied from the repo.
The script detects them or keeps the existing ones:

| File | Contents |
| --- | --- |
| `/etc/nixos/hardware-configuration.nix` | Disks and kernel modules. Kept; generated with `nixos-generate-config` if missing. |
| `/etc/nixos/host.nix` | User name, hostname, `stateVersion`, EFI or BIOS boot, laptop or desktop, swap UUID, NVIDIA driver and PRIME bus IDs, SSH keys. Hyprland setup only. Generated on first install, then kept. Regenerate with `--regen-host`. |
| `/etc/nixos/lazyflakes.nix` | Managed by lazyflakes. Kept. |
| `~/.config/fish/local.fish` | Secrets and machine settings (API keys, `OLLAMA_HOST`). On first install, `*_KEY`/`*_TOKEN`/`*_SECRET` exports are moved here from the old `config.fish`. |
| `~/.config/hypr/local.conf` | Monitors and input devices. Generated with middle-button scrolling for detected pointing sticks, then kept. |

### NixOS layout

- `nixos/configuration.hypr.nix`: current Hyprland system configuration, reads `host.nix`.
- `nixos/performance.nix`: zram, earlyoom, a memory-capped `dev.slice` (`dev <command>`), GC. Used by the Hyprland setup.
- `nixos/configuration.sway.nix`: the older Sway configuration, kept as it was. It is installed
  as `/etc/nixos/configuration.nix` when you pick Sway; `hardware-configuration.nix` is still kept.

## mvim

`mvim` is a second, plugin-free Neovim config in `~/.config/mvim` (netrw, ripgrep search,
built-in LSP and completion). Fish defines `alias mvim 'NVIM_APPNAME=mvim nvim'`.

## Vim-like Motions

This setup emphasizes `hjkl` for navigation across the entire system:

- **Neovim:** Standard vim motions and custom mappings.
- **Window Manager:** Focus and window movement using `SUPER + hjkl`.
