#!/bin/bash

# Clean up any leftover dead sockets from a previous system crash
rm -f /tmp/mpvsocket

# Start mpv headlessly, idle, locked to 100% volume
mpv --no-video \
    --volume=100 \
    --input-ipc-server=/tmp/mpvsocket \
    --idle=yes \
    --ytdl-raw-options=socket-timeout=5 &

# Start our single autoplay companion script in the background
~/.config/polybar/ytmusic/yt_autoplay.sh &
