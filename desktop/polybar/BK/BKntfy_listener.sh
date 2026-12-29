#!/bin/bash

TOPIC="CPCOMPANY-SHOUT"
FILE="/tmp/ntfy_msg"

# 1. INITIAL SYNC (important)
latest=$(curl -s "https://ntfy.sh/$TOPIC/json?poll=1")
echo "$latest" | jq -r '.message // "default message"' > "$FILE"

# 2. LIVE STREAM
while true; do
    curl -sN "https://ntfy.sh/$TOPIC/sse" | while IFS= read -r line; do
        [[ "$line" == data:* ]] || continue

        payload="${line#data: }"

        msg=$(echo "$payload" | jq -r '.message // empty')

        if [[ -n "$msg" && "$msg" != "null" ]]; then
            echo "$msg" > "$FILE"
        fi
    done

    echo "reconnecting..." >&2
    sleep 2
done
