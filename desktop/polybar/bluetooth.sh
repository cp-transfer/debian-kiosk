#!/bin/bash

ICON_OFF="○"
ICON_ON="●"

get_status() {
    bluetoothctl show | grep "Powered:" | awk '{print $2}'
}

get_device() {
    bluetoothctl info | grep "Name" | head -n 1 | cut -d ' ' -f2-
}

toggle_power() {
    state=$(get_status)
    if [ "$state" = "yes" ]; then
        bluetoothctl power off
    else
        bluetoothctl power on
    fi
}

if [ "$1" = "toggle" ]; then
    toggle_power
    exit
fi

POWER=$(get_status)

if [ "$POWER" = "yes" ]; then
    DEV=$(bluetoothctl devices Connected | awk '{print $3,$4,$5,$6,$7}')
    if [ -n "$DEV" ]; then
        TEXT=" BT ${ICON_ON} ${DEV}"
    else
        TEXT=" BT ${ICON_ON} Disc."
    fi
else
    TEXT=" BT ${ICON_OFF} Off"
fi

echo "$TEXT"
