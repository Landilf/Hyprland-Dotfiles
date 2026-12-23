#!/usr/bin/env bash

# Volume settings
STEP=2
MAX_VOLUME=100

# Handle Mic Mute
if [ "$1" == "mic-mute" ]; then
    wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle
    IS_MUTED=$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ | grep -q "MUTED" && echo "true" || echo "false")
    if [ "$IS_MUTED" == "true" ]; then
        ~/.config/hypr/scripts/osd.sh mic 0
    else
        ~/.config/hypr/scripts/osd.sh mic 1
    fi
    exit 0
fi

# Drop overlapping repeats instead of executing a backlog after key release.
RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
STATE_FILE="$RUNTIME_DIR/volume-control.state"
exec 9>"$RUNTIME_DIR/volume-control.lock"
flock -n -x 9 || exit 0

# Read the default sink and the EasyEffects connection from the same graph so
# device changes are picked up without a separate PipeWire inspection.
set -o pipefail
if ! SINKS=$(pw-dump | jq -r '
    [.[] | select(.type == "PipeWire:Interface:Node")] as $nodes |
    ([.[] | select(.type == "PipeWire:Interface:Metadata" and .props["metadata.name"] == "default") |
      .metadata[]? | select(.subject == 0 and .key == "default.audio.sink") | .value.name] | first // "-") as $default |
    ([.[] | select(.type == "PipeWire:Interface:Link") | .info.props as $link |
      select(any($nodes[]; .id == $link["link.output.node"] and
        .info.props["node.group"] == "ee_sink_group")) |
      $nodes[] | select(.id == $link["link.input.node"] and
        .info.props["media.class"] == "Audio/Sink" and
        (.info.props["node.virtual"] // false) != true) | .id] | unique | first // "-") as $output |
    [$default, $output] | @tsv'); then
    # A non-EasyEffects default can still be controlled if the graph is unavailable.
    DEFAULT_INFO=$(wpctl inspect @DEFAULT_AUDIO_SINK@) || exit 1
    if grep -Fq 'node.name = "easyeffects_sink"' <<< "$DEFAULT_INFO"; then
        exit 1
    fi
    SINKS=$'unknown\t-'
fi
IFS=$'\t' read -r DEFAULT_NAME EE_OUTPUT <<< "$SINKS"

# Older PipeWire metadata may omit the default name; inspect it in that case.
if [ "$DEFAULT_NAME" = "-" ]; then
    DEFAULT_INFO=$(wpctl inspect @DEFAULT_AUDIO_SINK@) || exit 1
    if grep -Fq 'node.name = "easyeffects_sink"' <<< "$DEFAULT_INFO"; then
        DEFAULT_NAME=easyeffects_sink
    fi
fi

OUTPUT_TARGET=@DEFAULT_AUDIO_SINK@
if [ "$DEFAULT_NAME" = "easyeffects_sink" ]; then
    if [ "$EE_OUTPUT" = "-" ] || [ -z "$EE_OUTPUT" ]; then
        notify-send -e -h string:x-canonical-private-synchronous:volume \
                    -u low -i audio-volume-muted-symbolic -t 1000 \
                    "Easy Effects: output device not connected"
        exit 1
    fi
    OUTPUT_TARGET=$EE_OUTPUT
fi

if ! VOLUME_DATA=$(wpctl get-volume "$OUTPUT_TARGET"); then
    exit 1
fi
CURRENT=$(echo "$VOLUME_DATA" | awk '{print int($2 * 100 + 0.5)}')
IS_MUTED=$(echo "$VOLUME_DATA" | grep -q "MUTED" && echo "true" || echo "false")
OBSERVED=$CURRENT

# PipeWire can briefly report the old value after a write. Reuse our last
# requested value only while that same observation is still pending.
NOW_MS=${EPOCHREALTIME/./}
NOW_MS=$((10#$NOW_MS / 1000))
if [ "$1" != "mute" ] && read -r LAST_TARGET LAST_OBSERVED LAST_REQUESTED LAST_MS 2>/dev/null < "$STATE_FILE"; then
    if [[ "$LAST_TARGET" == "$OUTPUT_TARGET" && "$LAST_OBSERVED" =~ ^[0-9]+$ &&
          "$LAST_REQUESTED" =~ ^[0-9]+$ && "$LAST_MS" =~ ^[0-9]+$ ]] &&
       (( NOW_MS >= LAST_MS && NOW_MS - LAST_MS <= 200 && CURRENT == LAST_OBSERVED )); then
        CURRENT=$LAST_REQUESTED
    fi
fi

if [ "$1" == "up" ]; then
    # Unmute if muted when raising volume
    if [ "$IS_MUTED" == "true" ]; then
        wpctl set-mute "$OUTPUT_TARGET" 0 || exit 1
        IS_MUTED=false
    fi

    NEW=$(( (CURRENT / STEP + 1) * STEP ))
    [ $NEW -gt $MAX_VOLUME ] && NEW=$MAX_VOLUME
    wpctl set-volume "$OUTPUT_TARGET" "${NEW}%" || exit 1
elif [ "$1" == "down" ]; then
    NEW=$(( CURRENT > 0 ? (CURRENT - 1) / STEP * STEP : 0 ))
    [ $NEW -lt 0 ] && NEW=0
    wpctl set-volume "$OUTPUT_TARGET" "${NEW}%" || exit 1
elif [ "$1" == "mute" ]; then
    wpctl set-mute "$OUTPUT_TARGET" toggle || exit 1
    # Mute readback can also lag, but does not need fast key repeats.
    sleep 0.05
    VOLUME_DATA=$(wpctl get-volume "$OUTPUT_TARGET") || exit 1
    NEW=$(echo "$VOLUME_DATA" | awk '{print int($2 * 100 + 0.5)}')
    IS_MUTED=$(echo "$VOLUME_DATA" | grep -q "MUTED" && echo "true" || echo "false")
    rm -f "$STATE_FILE"
else
    exit 1
fi

if [ "$1" != "mute" ]; then
    printf '%s %s %s %s\n' "$OUTPUT_TARGET" "$OBSERVED" "$NEW" "$NOW_MS" > "$STATE_FILE"
fi
flock -u 9
exec 9>&-

# Notification logic
if [ "$IS_MUTED" == "true" ]; then
    ~/.config/hypr/scripts/osd.sh muted "$NEW"
else
    ~/.config/hypr/scripts/osd.sh volume "$NEW"
fi
