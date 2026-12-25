#!/usr/bin/env bash

set -euo pipefail

LOW_HZ="${LOW_HZ:-60}"
HIGH_HZ="${HIGH_HZ:-144}"

source "$(dirname "${BASH_SOURCE[0]}")/lib/monitor.sh"

case "${1:---status}" in
    --status|--toggle) ;;
    --set) [[ -n ${2:-} ]] || exit 2 ;;
    *) echo "Usage: $0 [--status|--toggle|--set hz]" >&2; exit 2 ;;
esac

read_monitor
rate=${refresh%%.*}
case "${1:---status}" in
    --status)
        if (( rate >= HIGH_HZ )); then
            printf "󰄵 %sHz\n" "$rate"
        else
            printf "󰄴 %sHz\n" "$rate"
        fi
        ;;
    --toggle)
        if (( rate >= HIGH_HZ )); then
            apply_monitor_mode "$resolution" "$LOW_HZ"
        else
            apply_monitor_mode "$resolution" "$HIGH_HZ"
        fi
        ;;
    --set) apply_monitor_mode "$resolution" "$2" ;;
esac
