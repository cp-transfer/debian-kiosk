#!/bin/bash

APP="remmina"
LOCK="/tmp/polybar_remmina.lock"

if [ -e "$LOCK" ]; then
    exit 0
fi

touch "$LOCK"

if pgrep -x remmina >/dev/null; then
    wmctrl -a remmina 2>/dev/null || xdotool search --onlyvisible --class remmina windowactivate
else
    remmina &
fi

rm -f "$LOCK"
