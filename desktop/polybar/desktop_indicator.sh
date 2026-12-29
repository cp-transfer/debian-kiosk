#!/bin/bash

STATE="/tmp/polybar_busy"

while true; do
    if [ -f "$STATE" ]; then
        PID=$(cat "$STATE")

        if ps -p $PID > /dev/null 2>&1; then
            echo "%{T2}%{T-}"   # spinner while running
        else
            rm -f "$STATE"
            echo "%{T2}%{T-}"   # back to normal
        fi
    else
        echo "%{T2}%{T-}"
    fi

    sleep 0.1
done
