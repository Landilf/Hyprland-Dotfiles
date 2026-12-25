#!/usr/bin/env bash

set -euo pipefail

# Resolutions to cycle through (in order).
# 1440x900 removed because it causes side bars on a 16:9 1920x1080 panel.
RESOLUTIONS=(
    "1920x1080"
    "1280x720"
    "640x480"
)

source "$(dirname "${BASH_SOURCE[0]}")/lib/monitor.sh"

case "${1:---status}" in
    --status|--toggle) ;;
    --set) [[ -n ${2:-} ]] || exit 2 ;;
    *) echo "Usage: $0 [--status|--toggle|--set WxH]" >&2; exit 2 ;;
esac

read_monitor
case "${1:---status}" in
    --status) printf "%s\n" "$resolution" ;;
    --toggle)
        next=${RESOLUTIONS[0]}
        for i in "${!RESOLUTIONS[@]}"; do
            if [[ ${RESOLUTIONS[i]} == "$resolution" ]]; then
                next=${RESOLUTIONS[(i + 1) % ${#RESOLUTIONS[@]}]}
                break
            fi
        done
        apply_monitor_mode "$next" "$refresh"
        ;;
    --set) apply_monitor_mode "$2" "$refresh" ;;
esac
