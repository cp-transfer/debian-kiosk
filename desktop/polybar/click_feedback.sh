#!/bin/bash

STATE="/tmp/polybar_busy"

# run command in background
"$@" &
PID=$!

# store PID
echo $PID > "$STATE"

# wait until it finishes
wait $PID

# clear state
rm -f "$STATE"
