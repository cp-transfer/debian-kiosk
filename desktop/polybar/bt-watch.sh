#!/bin/bash

bluetoothctl | while read -r line; do
    echo "$line" | grep -q "Connected: yes" || continue

    # Only act if an A2DP device exists
    pactl list short sinks | grep -q "a2dp_sink" && \
    ~/.config/polybar/bt-audio-switch.sh
done
