#!/bin/sh
# Ends the programs behind some windows. usage: end-task.sh pid:window ...
# Asks first (TERM), and after 2 seconds stops what is still there (KILL).
for a in "$@"; do
    pid=${a%%:*}; win=${a#*:}
    [ "$pid" -gt 1 ] 2>/dev/null || continue
    # Older apps share one helper window server: ending that would take all of them down, so only close the window.
    case $(cat "/proc/$pid/comm" 2>/dev/null) in
        "") continue ;;
        xwayland*|Xwayland*|niri|qs|quickshell) niri msg action close-window --id "$win"; continue ;;
    esac
    born=$(cut -d' ' -f22 "/proc/$pid/stat")
    kill -TERM "$pid"
    ( sleep 2; [ "$(cut -d' ' -f22 "/proc/$pid/stat" 2>/dev/null)" = "$born" ] && kill -KILL "$pid" ) &
done
wait
