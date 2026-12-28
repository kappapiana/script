#!/bin/bash

# Apply settings exported by v4l2wrapper.sh after the startup delay.
# Usage: video_set.sh settings-file [delay [device-number | /dev/path]]
# Blank lines and lines starting with # in the settings file are ignored.

usage() {
    echo "Usage: $0 settings-file [delay [device-number | /dev/path]]" >&2
    exit 1
}

# A device is a number N (/dev/videoN) or a path such as
# /dev/v4l/by-id/..., which stays the same across reboots.
device_path() {
    if [[ $1 =~ ^[0-9]+$ ]]; then
        echo "/dev/video$1"
    elif [[ $1 == /dev/* ]]; then
        echo "$1"
    else
        return 1
    fi
}

delay=${2:-10}
if (( $# < 1 || $# > 3 )) || ! device=$(device_path "${3:-0}"); then
    usage
fi

# The first argument used to be the delay: explain the new usage.
if [[ $1 =~ ^[0-9]+$ && ! -e $1 ]]; then
    echo "$0: the first argument is now the settings file, not the delay." >&2
    echo "Create one with: v4l2wrapper.sh --export [device-number | /dev/path] > camera.txt" >&2
    usage
fi

# Validate the entire file before changing any controls.
mapfile -t lines < "$1" || exit 1
settings=()
n=0
for line in "${lines[@]}"; do
    (( n++ ))
    line=${line%$'\r'}                       # tolerate DOS line endings
    line=${line#"${line%%[![:space:]]*}"}    # trim leading whitespace
    line=${line%"${line##*[![:space:]]}"}    # trim trailing whitespace
    [[ -z $line || $line == \#* ]] && continue
    if [[ ! $line =~ ^[a-zA-Z0-9_]+=-?[0-9]+$ ]]; then
        echo "Invalid setting in $1, line $n: $line" >&2
        exit 1
    fi
    settings+=("$line")
done
if (( ${#settings[@]} == 0 )); then
    echo "No settings in $1" >&2
    exit 1
fi

sleep -- "$delay" || exit 1

# Some controls are refused until another one is set (e.g. focus_absolute
# while autofocus is on), and the driver may list them first. Apply
# everything, then retry what failed once the rest is in place.
failed=()
for setting in "${settings[@]}"; do
    v4l2-ctl -d "$device" -c "$setting" 2> /dev/null || failed+=("$setting")
done

status=0
for setting in "${failed[@]}"; do
    if ! v4l2-ctl -d "$device" -c "$setting"; then
        echo "Could not set $setting on $device" >&2
        status=1
    fi
done
exit "$status"
