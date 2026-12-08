function fish_right_prompt -d "Write out the right prompt"
    set_color 606060
    if set -q SSH_CONNECTION
        printf '%s@%s ' $USER (prompt_hostname)
    end
    date '+%T %m/%d'
end
