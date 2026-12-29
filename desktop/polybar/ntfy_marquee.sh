#!/bin/bash

WIDTH=100
DELAY=0.20

while true; do
    TEXT=$(cat /tmp/ntfy_msg 2>/dev/null || echo "")

    # If empty → show nothing (clean bar)
    if [ -z "$TEXT" ]; then
        echo " SIN NOTIFICACIONES NUEVAS PORFAVOR REVISAR CORREO Y GRUPO... "
        sleep 1
        continue
    fi

    # Short text → center it
    if [ ${#TEXT} -le $WIDTH ]; then
        printf "%*s\n" $(((${#TEXT} + WIDTH)/2)) "$TEXT"
        sleep 1
        continue
    fi

    # Long text → marquee
    SCROLL_TEXT="  $TEXT "

    for ((i=0; i<${#SCROLL_TEXT}; i++)); do
        printf "%-${WIDTH}s\n" "${SCROLL_TEXT:i:WIDTH}"
        sleep $DELAY
    done
done
