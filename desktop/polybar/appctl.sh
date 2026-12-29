#!/bin/bash

APP_CLASS="$1"

# 1. Quitamos las rutas y nos quedamos solo con el nombre del archivo (ej: launch_remmina.sh)
CLEAN_NAME=$(basename "$APP_CLASS")

# 2. Tomamos solo las 2 primeras letras de ese nombre (ej: la)
SHORT_NAME=${CLEAN_NAME:0:2}

# 3. Creamos el candado usando esas dos letras
LOCK="/tmp/appctl_${SHORT_NAME}.lock"

focus_app() {
    wmctrl -x -a "$APP_CLASS" 2>/dev/null \
    || xdotool search --onlyvisible --class "$APP_CLASS" windowactivate
}

launch_app() {

    [ -e "$LOCK" ] && exit 0

    touch "$LOCK"

    notify-send -t 1500 "Ejecutando..."

    setsid "$APP_CLASS" >/dev/null 2>&1 &

    (
        for i in {1..30}; do
            if wmctrl -lx | grep -qi "$APP_CLASS"; then
                rm -f "$LOCK"
                exit 0
            fi
            sleep 0.5
        done

        rm -f "$LOCK"
    ) &
}

if wmctrl -lx | grep -qi "$APP_CLASS"; then
    focus_app
else
    launch_app
fi
