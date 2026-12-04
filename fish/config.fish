if status is-interactive
    # Commands to run in interactive sessions can go here
end

function fish_greeting
end

fish_vi_key_bindings

set -gx EDITOR nvim
set -gx DEVENV_NO_TUI 1

# Theme (global, not universal: fish >= 4.3 migrates universal theme vars away)
set -g fish_color_normal normal
set -g fish_color_command normal
set -g fish_color_autosuggestion brblack
set -g fish_color_param normal
set -g fish_color_comment brblack

# PATH (fish_add_path skips duplicates and missing directories)
set -gx ASDF_DATA_DIR $HOME/.asdf
fish_add_path --global --move $HOME/.local/bin $ASDF_DATA_DIR/shims $HOME/.npm-global/bin

# Prisma needs the schema engine from nixpkgs; resolve it once and cache the store path.
if command -q nix-build
    set -l prisma_cache $HOME/.cache/prisma-schema-engine-path
    if not test -s $prisma_cache; or not test -d (cat $prisma_cache)
        mkdir -p (dirname $prisma_cache)
        nix-build '<nixpkgs>' -A prisma-engines --no-out-link 2>/dev/null >$prisma_cache
    end
    if test -s $prisma_cache
        set -gx PRISMA_SCHEMA_ENGINE_BINARY (cat $prisma_cache)/bin/schema-engine
    end
end

# Second, minimal Neovim config living in ~/.config/mvim
alias mvim 'NVIM_APPNAME=mvim nvim'

if test -x $HOME/linear
    alias linear "$HOME/linear"
end

if test -d $HOME/flowMEE
    alias spr "cd ~/flowMEE/ && devenv up redis postgres"
    alias s "cd ~/flowMEE/ && devenv shell -- make dev"
    alias b "cd ~/flowMEE/ && devenv shell -- make build"
end

# Machine-specific settings and secrets (API keys, hosts). Not tracked in git;
# install.sh creates it and keeps it across reinstalls.
if test -f $__fish_config_dir/local.fish
    source $__fish_config_dir/local.fish
end
