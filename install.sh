#!/usr/bin/env bash
# Installs these dotfiles into ~/.config and (on NixOS) /etc/nixos.

set -euo pipefail

GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[0;33m'
RED='\033[0;31m'
NC='\033[0m'

info() { echo -e "${BLUE}$*${NC}"; }
ok()   { echo -e "${GREEN}$*${NC}"; }
warn() { echo -e "${YELLOW}$*${NC}"; }
err()  { echo -e "${RED}$*${NC}" >&2; }

cd "$(dirname "$(readlink -f "$0")")"

WM=""
SKIP_NIXOS=0

while [ $# -gt 0 ]; do
    case "$1" in
        --wm) WM="${2:-}"; shift 2 ;;
        --wm=*) WM="${1#--wm=}"; shift ;;
        --skip-nixos) SKIP_NIXOS=1; shift ;;
        -h|--help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) err "Unknown option: $1"; exit 1 ;;
    esac
done

if [ "$(id -u)" -eq 0 ]; then
    err "Run this as your normal user, not root (sudo is requested when needed)."
    exit 1
fi

CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"

# ------------------------------------------------------------------------------
# Window manager choice
# ------------------------------------------------------------------------------

if [ -z "$WM" ]; then
    default_wm="hypr"
    if [ -n "${SWAYSOCK:-}" ]; then
        default_wm="sway"
    fi
    info "Choose your Window Manager:"
    echo "1) Hyprland (Modern, Blur, Animations)"
    echo "2) Sway (Optimized, Stable, Low RAM)"
    read -rp "Enter choice [1-2] (default: $default_wm): " wm_choice
    case "${wm_choice:-}" in
        1) WM="hypr" ;;
        2) WM="sway" ;;
        "") WM="$default_wm" ;;
        *) err "Invalid choice."; exit 1 ;;
    esac
fi

case "$WM" in
    hypr|sway) ok "Using $WM." ;;
    *) err "Unknown window manager: $WM (expected hypr or sway)"; exit 1 ;;
esac

info "Starting minimal-dots installation..."

# ------------------------------------------------------------------------------
# User configuration
# ------------------------------------------------------------------------------

mkdir -p "$HOME/Pictures" "$CONFIG"

ok "Copying wallpapers to ~/Pictures..."
cp wallpaper.jpg wallpaper2.jpg "$HOME/Pictures/"

# install_config <dir> [files to carry over from the previous install...]
install_config() {
    local dir=$1; shift
    local dest="$CONFIG/$dir"
    [ -d "$dir" ] || return 0

    ok "Installing $dir..."
    if [ -e "$dest" ]; then
        rm -rf "$dest.bak"
        mv "$dest" "$dest.bak"
        echo "  Backed up previous config to $dest.bak"
    fi
    cp -r "$dir" "$dest"

    local keep
    for keep in "$@"; do
        if [ -e "$dest.bak/$keep" ]; then
            mkdir -p "$(dirname "$dest/$keep")"
            cp -a "$dest.bak/$keep" "$dest/$keep"
        fi
    done
}

install_config fish

install_config dunst
install_config foot
install_config nvim

if [ "$WM" = "hypr" ]; then
    install_config hypr
else
    install_config sway
fi

ok "Installing waybar for $WM..."
if [ -e "$CONFIG/waybar" ]; then
    rm -rf "$CONFIG/waybar.bak"
    mv "$CONFIG/waybar" "$CONFIG/waybar.bak"
fi
mkdir -p "$CONFIG/waybar"
cp waybar/style.css "$CONFIG/waybar/"
cp "waybar/config.$WM" "$CONFIG/waybar/config"

# ------------------------------------------------------------------------------
# NixOS configuration
# ------------------------------------------------------------------------------

if [ "$SKIP_NIXOS" -eq 1 ]; then
    warn "Skipping NixOS configuration (--skip-nixos)."
elif [ ! -e /etc/NIXOS ]; then
    warn "Not running on NixOS, skipping /etc/nixos."
else
    info "Requesting sudo to install the NixOS configuration to /etc/nixos..."
    sudo mkdir -p /etc/nixos

    if [ -n "$(ls -A /etc/nixos 2>/dev/null)" ]; then
        echo "Backing up /etc/nixos to /etc/nixos.bak"
        sudo rm -rf /etc/nixos.bak
        sudo cp -a /etc/nixos /etc/nixos.bak
    fi

    # Hardware scan: always this machine's own, never the repo's.
    if [ ! -f /etc/nixos/hardware-configuration.nix ]; then
        warn "No hardware-configuration.nix found, generating one."
        sudo nixos-generate-config --show-hardware-config \
            | sudo tee /etc/nixos/hardware-configuration.nix >/dev/null
    fi

    if [ ! -f /etc/nixos/lazyflakes.nix ]; then
        sudo tee /etc/nixos/lazyflakes.nix >/dev/null <<'EOF'
# Managed by lazyflakes: this file is rewritten whenever packages are added
# or removed there, so changes made here by hand are lost.
{ config, lib, pkgs, ... }:
{
  environment.systemPackages = [
  ];
}
EOF
    fi

    sudo cp "nixos/configuration.$WM.nix" /etc/nixos/configuration.nix

    ok "Installed the NixOS configuration for $WM."
    info "Apply with: sudo nixos-rebuild switch"
fi

info "Installation complete! Please restart your session or reload configs."
