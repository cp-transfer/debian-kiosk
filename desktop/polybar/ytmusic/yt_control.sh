#!/bin/bash

SOCKET="/tmp/mpvsocket"
ACTION=$1
TARGET=$2

# Check if mpv is actually running before sending commands
if [ ! -S "$SOCKET" ]; then
    echo "Error: Music engine is not running."
    exit 1
fi

case "$ACTION" in
    toggle)
        # 1. Ask mpv if it is currently paused (returns "true" or "false")
        PAUSED=$(python3 -c "import socket, json; s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.connect('$SOCKET'); s.sendall(b'{\"command\": [\"get_property\", \"pause\"]}\n'); response = s.recv(1024).decode(); print(json.loads(response.split('\n')[0]).get('data',''))" 2>/dev/null)

        # 2. Force the absolute correct opposite state
        if [ "$PAUSED" = "True" ]; then
            # If paused, force it to play
            python3 -c "import socket; s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.connect('$SOCKET'); s.sendall(b'{\"command\": [\"set_property\", \"pause\", false]}\n')"
        else
            # If playing, force it to pause
            python3 -c "import socket; s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.connect('$SOCKET'); s.sendall(b'{\"command\": [\"set_property\", \"pause\", true]}\n')"
        fi
        ;;

    play)
        # Clears current song, loads new search URL
        python3 -c "import socket; s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.connect('$SOCKET'); s.sendall(b'{\"command\": [\"loadfile\", \"$TARGET\", \"replace\"]}\n')"
        # Short pause to let mpv load the stream data safely
        sleep 0.2
        # Explicitly force unpause so it starts playing immediately
        python3 -c "import socket; s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.connect('$SOCKET'); s.sendall(b'{\"command\": [\"set_property\", \"pause\", false]}\n')"
        ;;
    quit)
        # Shuts down engine completely
        python3 -c "import socket; s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.connect('$SOCKET'); s.sendall(b'{\"command\": [\"quit\"]}\n')"
        ;;
    *)
        echo "Usage: $0 {toggle|play \"URL\"|quit}"
        ;;
esac
