# Keep both controls on the same output for the entire operation.
read_monitor() {
    local state
    state=$(hyprctl monitors -j | jq -er '
        (map(select(.name == "eDP-1"))[0] // .[0] // error("No active monitor"))
        | [.name, "\(.width)x\(.height)", .refreshRate, "\(.x)x\(.y)", .scale]
        | @tsv') || return 1
    IFS=$'\t' read -r monitor resolution refresh position scale <<< "$state"
}

apply_monitor_mode() {
    local size=$1 hz=$2
    [[ $size =~ ^[0-9]+x[0-9]+$ && $hz =~ ^[0-9]+([.][0-9]+)?$ ]] || return 2
    [[ $monitor =~ ^[[:alnum:]_.:-]+$ && $position =~ ^-?[0-9]+x-?[0-9]+$ && $scale =~ ^[0-9]+([.][0-9]+)?$ ]] || return 1
    hyprctl eval "hl.monitor({ output = \"$monitor\", mode = \"${size}@${hz}\", position = \"$position\", scale = $scale })" >/dev/null
}
