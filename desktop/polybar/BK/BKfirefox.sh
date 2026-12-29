#!/bin/bash

APP="firefox"

# prevent double-click spawns
LOCK="/tmp/polybar_firefox.lock"
if [ -e "$LOCK" ]; then
    exit 0
fi
touch "$LOCK"

if pgrep -x firefox >/dev/null; then
    wmctrl -a firefox 2>/dev/null || xdotool search --onlyvisible --class firefox windowactivate
else
    firefox &
fi

rm -f "$LOCK"
