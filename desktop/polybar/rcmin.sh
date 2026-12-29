#!/bin/bash

APP_CLASS="$1"

WIN_ID=$(xdotool getactivewindow)
WIN_CLASS=$(xprop -id "$WIN_ID" WM_CLASS 2>/dev/null)

# only act if window belongs to target app
echo "$WIN_CLASS" | grep -i "$APP_CLASS" >/dev/null || exit 0

xdotool windowminimize "$WIN_ID"
