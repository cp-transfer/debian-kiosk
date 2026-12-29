#!/bin/bash
SOCKET="/tmp/mpvsocket"

# If the socket file doesn't exist, tell Polybar we are offline
if [ ! -S "$SOCKET" ]; then
    echo "Offline"
    exit 0
fi

# 1. Grab Title and Pause state via pure Python socket hooks
TITLE=$(python3 -c "import socket, json; s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.connect('$SOCKET'); s.sendall(b'{\"command\": [\"get_property\", \"media-title\"]}\n'); response = s.recv(1024).decode(); print(json.loads(response.split('\n')[0]).get('data',''))" 2>/dev/null)
PAUSED=$(python3 -c "import socket, json; s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.connect('$SOCKET'); s.sendall(b'{\"command\": [\"get_property\", \"pause\"]}\n'); response = s.recv(1024).decode(); print(json.loads(response.split('\n')[0]).get('data',''))" 2>/dev/null)

# 2. Handle Idle or Empty States
if [ -z "$TITLE" ] || [ "$TITLE" = "None" ]; then
    echo "Idle"
    exit 0
fi

# 3. Trim length to exactly 25 characters max to preserve kiosk space
MAX_LEN=25
if [ ${#TITLE} -gt $MAX_LEN ]; then
    TITLE="${TITLE:0:$MAX_LEN}..."
fi

# 4. Print structured formatting to Polybar
if [ "$PAUSED" = "True" ]; then
    echo "$TITLE  Play"
else
    echo "$TITLE  Pause"
fi
