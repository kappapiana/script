#!/bin/bash

# Apply settings exported by v4l2wrapper.sh after the startup delay.
delay=${2:-10}
device=${3:-2}
if (( $# < 1 || $# > 3 )) || [[ ! $device =~ ^[0-9]+$ ]]; then
    echo "Usage: $0 settings-file [delay [device-number]]" >&2
    exit 1
fi

# Validate the entire file before changing any controls.
mapfile -t settings < "$1" || exit 1
if (( ${#settings[@]} == 0 )); then
    echo "No settings in $1" >&2
    exit 1
fi
for setting in "${settings[@]}"; do
    if [[ ! $setting =~ ^[a-zA-Z0-9_]+=-?[0-9]+$ ]]; then
        echo "Invalid setting in $1: $setting" >&2
        exit 1
    fi
done

sleep -- "$delay" || exit 1
for setting in "${settings[@]}"; do
    v4l2-ctl -d "/dev/video$device" -c "$setting" || exit 1
done
