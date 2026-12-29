#!/bin/bash

# Launch single line input bar with a clean text prompt
QUERY=$(rofi -dmenu -p "Search YTMusic:" -theme-str 'window {width: 35%;} listview {lines: 0;}')

# Exit if user hits Escape or leaves search blank
if [ -z "$QUERY" ]; then
    exit 0
fi

# 1. DROP THE SIGNAL BRIDGE HERE (This wakes up the autoplay daemon)
echo "$QUERY" > /tmp/ytsearch_query

# Direct search query replacement
~/.config/polybar/ytmusic/yt_control.sh play "ytdl://ytsearch1:$QUERY - topic"
