function fish_title
    set -l cmd $argv[1]

    switch $cmd
        case 'claude*'
            echo 'Claude'
        case 'codex*'
            echo 'Codex'
        case 'nvim*' 'vim*'
            echo 'nvim'
        case 'spotatui*'
            echo 'spotatui'
        case 'siggy*'
            echo 'siggy'
        case 'lazygit*'
            echo 'lazygit'
        case '*'
            echo 'fish'
    end
end
