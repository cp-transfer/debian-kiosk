#!/bin/bash

LOCK="/tmp/printer_test.lock"

if [ -e "$LOCK" ]; then
    notify-send "Impresora" "Espere..."
    exit 0
fi

touch "$LOCK"

(
lp -d thermal /opt/kiosk/printer/logo.png

notify-send "Impresora" "Prueba enviada"

sleep 3

rm -f "$LOCK"
) &
