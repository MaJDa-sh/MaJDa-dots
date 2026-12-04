#!/usr/bin/env bash
# Installs these dotfiles into ~/.config and (on NixOS) /etc/nixos.
#
# Files that only make sense on one machine are never copied from the repo:
#   /etc/nixos/hardware-configuration.nix  kept as is (generated if missing)
#   /etc/nixos/host.nix                    Hyprland setup only: generated from this
#                                          machine (user, boot loader, GPU, swap, SSH
#                                          keys, ...) and kept
#   /etc/nixos/lazyflakes.nix              kept (managed by lazyflakes)
#   ~/.config/fish/local.fish              secrets / machine settings, kept
#   ~/.config/hypr/local.conf              monitors / input devices, kept
#
# The Sway option is the older, unchanged setup: nixos/configuration.sway.nix is
# installed as configuration.nix as before (hardware-configuration.nix is still kept).
#
# Usage: ./install.sh [--wm hypr|sway] [--skip-nixos] [--regen-host] [--print-host]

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
REGEN_HOST=0
PRINT_HOST=0

while [ $# -gt 0 ]; do
    case "$1" in
        --wm) WM="${2:-}"; shift 2 ;;
        --wm=*) WM="${1#--wm=}"; shift ;;
        --skip-nixos) SKIP_NIXOS=1; shift ;;
        --regen-host) REGEN_HOST=1; shift ;;
        --print-host) PRINT_HOST=1; shift ;;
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
# Machine detection (used for /etc/nixos/host.nix and hypr/local.conf)
# ------------------------------------------------------------------------------

nix_str() {
    # Quote a value as a Nix string literal.
    local s=$1
    s=${s//\\/\\\\}
    s=${s//\"/\\\"}
    s=${s//\$\{/\\\$\{}
    printf '"%s"' "$s"
}

# "0000:01:00.0" -> "PCI:1:0:0" (NixOS wants decimal numbers)
pci_bus_id() {
    local addr=${1#*:}            # 01:00.0
    local bus=${addr%%:*}
    local rest=${addr#*:}
    local dev=${rest%%.*}
    local fn=${rest#*.}
    printf 'PCI:%d:%d:%d' "$((16#$bus))" "$((16#$dev))" "$((16#$fn))"
}

detect_state_version() {
    local v=""
    for f in /etc/nixos/host.nix /etc/nixos/configuration.nix; do
        [ -f "$f" ] || continue
        v=$(grep -oE 'stateVersion *= *"[0-9]+\.[0-9]+"' "$f" | grep -oE '[0-9]+\.[0-9]+' | head -n1 || true)
        [ -n "$v" ] && break
    done
    if [ -z "$v" ] && command -v nixos-version >/dev/null; then
        v=$(nixos-version | grep -oE '^[0-9]+\.[0-9]+' || true)
    fi
    echo "${v:-25.11}"
}

# Prints the nvidia attrset for host.nix.
detect_nvidia() {
    command -v lspci >/dev/null || { echo '{ enable = false; }'; return; }

    local gpus nv nv_addr chip pkg open igpu_line igpu_addr
    gpus=$(lspci -D -nn | grep -E '\[03(00|02|80)\]' || true)
    nv=$(echo "$gpus" | grep '\[10de:' | head -n1 || true)
    if [ -z "$nv" ]; then
        echo '{ enable = false; }'
        return
    fi

    nv_addr=${nv%% *}
    chip=$(echo "$nv" | grep -oE '\b(G[A-Z]|TU|AD|GB|GH)[0-9]{3}' | head -n1 || true)
    case "$chip" in
        TU*|GA*|AD*|GB*|GH*) pkg="stable"; open="true" ;;   # Turing and newer
        GM*|GP*|GV*)         pkg="legacy_580"; open="false" ;; # Maxwell/Pascal/Volta
        GK*)                 pkg="legacy_470"; open="false" ;; # Kepler
        "")                  pkg="stable"; open="false" ;;
        *)
            # Fermi and older: no supported proprietary driver, keep nouveau.
            echo "{ enable = false; } # $chip is too old for the proprietary driver"
            return ;;
    esac

    echo "{"
    echo "    enable = true; # $(echo "$nv" | sed -E 's/^[^ ]+ [^:]+: //')"
    echo "    package = \"$pkg\";"
    echo "    open = $open;"

    igpu_line=$(echo "$gpus" | grep -E '\[(8086|1002):' | head -n1 || true)
    if [ -n "$igpu_line" ]; then
        igpu_addr=${igpu_line%% *}
        echo "    prime = true;"
        echo "    nvidiaBusId = \"$(pci_bus_id "$nv_addr")\";"
        if echo "$igpu_line" | grep -q '\[8086:'; then
            echo "    intelBusId = \"$(pci_bus_id "$igpu_addr")\";"
        else
            echo "    amdgpuBusId = \"$(pci_bus_id "$igpu_addr")\";"
        fi
    else
        echo "    prime = false;"
    fi
    echo "  }"
}

detect_swap_uuid() {
    local dev uuid
    dev=$(swapon --show=NAME,TYPE --noheadings 2>/dev/null | awk '$2 == "partition" && $1 !~ /zram/ {print $1; exit}')
    if [ -n "$dev" ]; then
        uuid=$(lsblk -no UUID "$dev" 2>/dev/null | head -n1)
        if [ -n "$uuid" ]; then
            echo "\"$uuid\""
            return
        fi
    fi
    echo "null"
}

detect_ssh_keys() {
    # Keys NixOS already manages for this user, so a rebuild keeps them.
    local f="/etc/ssh/authorized_keys.d/$USER"
    [ -r "$f" ] || return 0
    while IFS= read -r key; do
        case "$key" in ''|'#'*) continue ;; esac
        echo "    $(nix_str "$key")"
    done < "$f"
}

generate_host_nix() {
    local efi=false efi_mount="/boot" grub_dev="nodev" laptop=false

    if [ -d /sys/firmware/efi ]; then
        efi=true
        for m in /boot/efi /boot; do
            if [ "$(findmnt -no FSTYPE "$m" 2>/dev/null)" = "vfat" ]; then
                efi_mount=$m
                break
            fi
        done
    else
        local root_src parent
        root_src=$(findmnt -no SOURCE / 2>/dev/null || true)
        parent=$(lsblk -no PKNAME "$root_src" 2>/dev/null | head -n1 || true)
        [ -n "$parent" ] && grub_dev="/dev/$parent"
    fi

    if ls -d /sys/class/power_supply/BAT* >/dev/null 2>&1; then
        laptop=true
    fi

    cat <<EOF
# Machine-specific values for this NixOS install, generated by install.sh on
# $(date +%Y-%m-%d). install.sh keeps this file on later runs; edit it by
# hand or regenerate it with \`./install.sh --regen-host\`.
{
  user = $(nix_str "$USER");
  hostName = $(nix_str "$(hostname 2>/dev/null || cat /etc/hostname)");

  # Release this machine was first installed with. Never bump it casually.
  stateVersion = $(nix_str "$(detect_state_version)");

  laptop = $laptop;

  efi = $efi;
  efiSysMountPoint = $(nix_str "$efi_mount");
  grubDevice = $(nix_str "$grub_dev"); # only used when efi = false

  # Swap partition referenced by UUID (device names can change between boots).
  swapUuid = $(detect_swap_uuid);

  nvidia = $(detect_nvidia);

  sshAuthorizedKeys = [
$(detect_ssh_keys)
  ];
}
EOF
}

# Pointing sticks (TrackPoint, or the "<touchpad> Mouse" node of Dell/HP combo
# touchpads): scroll by holding the middle button. Prints device names.
detect_pointing_sticks() {
    [ -r /proc/bus/input/devices ] || return 0
    awk '
        /^N:/ { name = $0; sub(/^N: Name="/, "", name); sub(/"$/, "", name)
                names[name] = 1; order[++n] = name }
        END {
            for (i = 1; i <= n; i++) {
                nm = order[i]
                base = nm; sub(/ Mouse$/, "", base)
                if ((nm ~ / Mouse$/ && (base " Touchpad") in names) ||
                    nm ~ /TrackPoint|Pointing Stick|DualPoint Stick/)
                    print nm
            }
        }' /proc/bus/input/devices | sort -u
}

write_hypr_local() {
    local f="$CONFIG/hypr/local.conf"
    [ -f "$f" ] && return 0
    {
        echo "# Machine-specific Hyprland settings, generated by install.sh."
        echo "# This file is not tracked in git and survives reinstalls."
        echo "#"
        echo "# Example: monitor = eDP-1,1920x1080@60,0x0,1"
        while IFS= read -r name; do
            [ -n "$name" ] || continue
            local hname
            hname=$(echo "$name" | tr '[:upper:]' '[:lower:]' | tr ' ' '-')
            cat <<EOF

device {
    name = $hname

    scroll_method = on_button_down
    scroll_button = 274
}
EOF
        done < <(detect_pointing_sticks)
    } > "$f"
    ok "Generated $f"
}

# Builds ~/.config/fish/local.fish for a machine that does not have one yet,
# moving secrets out of an old config.fish and the Ollama host out of an old
# nvim config. Must run before the old configs are moved to *.bak.
LOCAL_FISH_SEED=""
prepare_local_fish() {
    [ -f "$CONFIG/fish/local.fish" ] && return 0
    local secrets="" ollama=""
    if [ -f "$CONFIG/fish/config.fish" ]; then
        secrets=$(grep -E '^\s*set\s+(-[a-zA-Z]*x[a-zA-Z]*|--export|--global --export)\s+[A-Za-z0-9_]*(KEY|TOKEN|SECRET|PASSWORD)[A-Za-z0-9_]*\s' \
            "$CONFIG/fish/config.fish" || true)
    fi
    if [ -f "$CONFIG/nvim/plugin/ollama.nvim.lua" ]; then
        ollama=$(grep -oE 'url *= *"https?://[^"]+"' "$CONFIG/nvim/plugin/ollama.nvim.lua" \
            | grep -oE 'https?://[^"]+' | head -n1 || true)
        case "$ollama" in *127.0.0.1*|*localhost*) ollama="" ;; esac
    fi
    LOCAL_FISH_SEED="# Machine-specific fish settings and secrets. Not tracked in git;
# install.sh keeps this file across reinstalls.
"
    [ -n "$secrets" ] && LOCAL_FISH_SEED+="
$secrets
"
    [ -n "$ollama" ] && LOCAL_FISH_SEED+="
set -gx OLLAMA_HOST $ollama
"
    return 0
}

# ------------------------------------------------------------------------------
# --print-host: show what would be generated and stop
# ------------------------------------------------------------------------------

if [ "$PRINT_HOST" -eq 1 ]; then
    generate_host_nix
    echo
    echo "# Pointing sticks:"
    detect_pointing_sticks | sed 's/^/#   /'
    exit 0
fi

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

prepare_local_fish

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

# fish_variables holds universal variables of this machine; never shipped.
install_config fish local.fish fish_variables completions
if [ ! -f "$CONFIG/fish/local.fish" ]; then
    printf '%s' "$LOCAL_FISH_SEED" > "$CONFIG/fish/local.fish"
    chmod 600 "$CONFIG/fish/local.fish"
    ok "Created $CONFIG/fish/local.fish"
fi

install_config dunst
install_config foot
install_config nvim
install_config mvim # second config, started with `mvim` (NVIM_APPNAME=mvim)

if [ "$WM" = "hypr" ]; then
    install_config hypr local.conf
    rm -f "$CONFIG/hypr/hyprpaper.conf.in"
    sed "s|@WALLPAPER@|$HOME/Pictures/wallpaper.jpg|" hypr/hyprpaper.conf.in > "$CONFIG/hypr/hyprpaper.conf"
    write_hypr_local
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
cp -r waybar/scripts "$CONFIG/waybar/"
chmod +x "$CONFIG"/waybar/scripts/*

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

    if [ "$WM" = "hypr" ]; then
        if [ ! -f /etc/nixos/host.nix ] || [ "$REGEN_HOST" -eq 1 ]; then
            generate_host_nix | sudo tee /etc/nixos/host.nix.new >/dev/null
            sudo mv /etc/nixos/host.nix.new /etc/nixos/host.nix
            ok "Generated /etc/nixos/host.nix from this machine:"
            sed 's/^/    /' /etc/nixos/host.nix
        else
            echo "Kept /etc/nixos/host.nix (use --regen-host to redetect)."
        fi

        sudo cp nixos/performance.nix /etc/nixos/
        sudo cp nixos/configuration.hypr.nix /etc/nixos/configuration.nix
    else
        sudo cp nixos/configuration.sway.nix /etc/nixos/configuration.nix
    fi

    ok "Installed the NixOS configuration for $WM."
    info "Review /etc/nixos/host.nix, then apply with: sudo nixos-rebuild switch"
fi

info "Installation complete! Please restart your session or reload configs."
