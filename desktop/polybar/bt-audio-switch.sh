#!/bin/bash

sleep 2

# Get currently available Bluetooth AUDIO sinks only (A2DP)
BT_SINK=$(pactl list short sinks | awk '/bluez_output.*a2dp_sink/ {print $2; exit}')

# Get current default sink
CURRENT=$(pactl info | awk -F': ' '/Default Sink/ {print $2}')

# If no BT audio device exists → do nothing (stay on speakers)
if [ -z "$BT_SINK" ]; then
    exit 0
fi

# If already using BT sink → do nothing
if [ "$CURRENT" = "$BT_SINK" ]; then
    exit 0
fi

# Switch default sink to Bluetooth
pactl set-default-sink "$BT_SINK"

# Move all active audio streams to BT
pactl list short sink-inputs | awk '{print $1}' | while read stream; do
    pactl move-sink-input "$stream" "$BT_SINK"
done
