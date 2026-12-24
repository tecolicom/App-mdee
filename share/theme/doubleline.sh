# Doubleline theme - give h4 a double underline where it is known to work
# ESC[4:2m shows as a background color, loses the whole sequence or turns
# into another attribute in many terminals, so this is a list of good ones.
# Inside tmux and screen the variables tell about the outer terminal only.
# herdr (0.9.5) sends it to the outer terminal as it is, and does not tell
# which that is: the environment of its clients does.  Terminal.app shows
# no underline at all for it, so none is sent when it is one of them.
case ${TERM:-} in
screen*|tmux*) ;;
*)
    case ${TERM_PROGRAM:-} in
    iTerm.app|ghostty|vscode|WezTerm) _double=1 ;;
    herdr)
        ps xeww -o command= 2>/dev/null | grep -v '^[^ ]*herdr server ' |
            grep '^[^ ]*herdr .*TERM_PROGRAM=Apple_Terminal' >/dev/null || _double=1 ;;
    esac
    [[ ${KITTY_WINDOW_ID:-}${ALACRITTY_WINDOW_ID:-}${KONSOLE_VERSION:-}${WT_SESSION:-} ]] && _double=1
    (( ${VTE_VERSION:-0} >= 5200 )) && _double=1
    [[ ${_double:-} ]] && md_config+=(h4='${base}U:2;D')
    unset _double
    ;;
esac
