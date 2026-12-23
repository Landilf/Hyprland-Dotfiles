#!/usr/bin/env bash
set -eu

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
method=toggle
args=()
if [[ "${1:-}" == "--applications" ]]; then
    method=toggleApplications
elif [[ "${1:-}" == "--wallpapers" ]]; then
    method=toggleWallpapers
elif [[ "${1:-}" == "--power" ]]; then
    method=togglePower
elif [[ "${1:-}" == "--page" && -n "${2:-}" ]]; then
    method=showPage
    args=("$2")
fi
if qs ipc -p "$script_dir/shell.qml" call menu "$method" "${args[@]}" >/dev/null 2>&1; then
    exit 0
fi
QS_ICON_THEME=Papirus-Black quickshell --daemonize --no-duplicate --path "$script_dir/shell.qml"
for _ in {1..50}; do
    if qs ipc -p "$script_dir/shell.qml" call menu "$method" "${args[@]}" >/dev/null 2>&1; then
        exit 0
    fi
    sleep 0.05
done
exit 1
