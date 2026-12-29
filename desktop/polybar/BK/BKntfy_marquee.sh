#!/bin/bash

WIDTH=80
DELAY=0.20

while true; do
    TEXT=$(cat /tmp/ntfy_msg 2>/dev/null || echo "SIN NOTIFICACIONES ... REVISAR CORREO PARA ESTAR AL TANTO ...")

    # If short → static display
    if [ ${#TEXT} -le $WIDTH ]; then
        printf "%-${WIDTH}s\n" "$TEXT"
        sleep 1
        continue
    fi

    SCROLL_TEXT="$TEXT   "

    for ((i=0; i<${#SCROLL_TEXT}; i++)); do
        printf "%-${WIDTH}s\n" "${SCROLL_TEXT:i:WIDTH}"
        sleep $DELAY
    done
done
