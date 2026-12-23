#!/usr/bin/env bash

state=$(qs ipc -p "$HOME/.config/quickshell/notifications" prop get center dnd 2>/dev/null) || state=unavailable
case "$state" in
    true) printf '%s\n' '{"text":"󰪓","tooltip":"Do Not Disturb: on","class":"dnd"}' ;;
    false) printf '%s\n' '{"text":"󰂜","tooltip":"Do Not Disturb: off","class":"normal"}' ;;
    *) printf '%s\n' '{"text":"󰂜","tooltip":"Notification center unavailable","class":"unavailable"}' ;;
esac
