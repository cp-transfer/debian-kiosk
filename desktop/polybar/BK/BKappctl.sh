#!/bin/bash

APP_CLASS="$1"
LOCK="/tmp/appctl_${APP_CLASS}.lock"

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
