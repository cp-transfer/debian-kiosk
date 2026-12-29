#!/bin/bash

NTFY_URL="https://ntfy.sh/CP-APERTURA-CIERRE"

USER_NAME="$(whoami)"
HOST_NAME="$(hostname)"
DATE_TIME="$(date '+[%H:%M] %Y-%m-%d')"

choice=$(echo -e "Apagar\nReiniciar\nCancelar" | rofi -dmenu -p "Power Menu:" -theme-str 'window {width: 20%;} listview {lines: 3;}' )

case "$choice" in
    Apagar)
        ACTION="Apagando..."
        notify-send "Apagando..."
        curl -s --max-time 2 \
            -d "($HOST_NAME) $ACTION $DATE_TIME" \
            "$NTFY_URL" &
        sleep 2
        systemctl poweroff
        ;;
    Reiniciar)
        ACTION="Reiniciando..."
        notify-send "Reiniciando..."
        curl -s --max-time 2 \
            -d "($HOST_NAME) $ACTION $DATE_TIME" \
            "$NTFY_URL" &
        sleep 2
        systemctl reboot
        ;;
    *)
        exit 0
        ;;
esac
