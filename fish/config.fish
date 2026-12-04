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
