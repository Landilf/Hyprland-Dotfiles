#!/usr/bin/env bash

# Keep the hardware controls usable if the OSD process is unavailable.
if ! qs ipc -p "$HOME/.config/quickshell/osd" call osd display "$1" "$2" >/dev/null 2>&1; then
    case "$1" in
        volume) message="Volume: $2%" ;;
        muted) message="Muted" ;;
        brightness) message="Brightness: $2%" ;;
        mic) [ "$2" = 0 ] && message="Mic Muted" || message="Mic Unmuted" ;;
        *) exit 1 ;;
    esac
    notify-send -e -h "string:x-canonical-private-synchronous:osd-$1" -u low -t 1000 "$message"
fi
