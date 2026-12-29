#!/bin/bash

TOPIC="CPCOMPANY-SHOUT"
FILE="/tmp/ntfy_msg"

# STEP 0 - ENSURE FILE EXISTS
touch "$FILE"

# MAIN LOOP
while true; do
    
    # 1. Wait for internet connection
    if ! curl -sI --max-time 3 "https://ntfy.sh/$TOPIC" > /dev/null; then
        echo "Waiting for internet connection..." >&2
        sleep 10
        continue
    fi

    echo "Internet connected. Syncing latest message state..." >&2
    
    # 2. REFRESH ON CONNECT: Fetch the last message from the server right now
    latest_json=$(curl -s --max-time 5 "https://ntfy.sh/$TOPIC/json?poll=1&since=all")
    msg=$(echo "$latest_json" | jq -r 'select(.event=="message") | .message' | tail -n 1)

    if [[ -n "$msg" ]]; then
        if [[ "$msg" == "!clear" ]]; then
            : > "$FILE"
        else
            echo "$msg" > "$FILE"
        fi
    fi

    echo "Opening live stream..." >&2

    # 3. LIVE STREAM: Stay open and look for new messages
    while IFS= read -r line; do

        [[ "$line" == data:* ]] || continue

        payload="${line#data: }"
        event_type=$(echo "$payload" | jq -r '.event // empty')
        
        [[ "$event_type" == "message" ]] || continue

        msg=$(echo "$payload" | jq -r '.message // empty')

        if [[ "$msg" == "!clear" ]]; then
            : > "$FILE"
        elif [[ -n "$msg" ]]; then
            echo "$msg" > "$FILE"
        fi

    done < <(curl -sN --max-time 1800 "https://ntfy.sh/$TOPIC/sse")

    echo "Stream disconnected. Rechecking network in 5 seconds..." >&2
    sleep 5
done
