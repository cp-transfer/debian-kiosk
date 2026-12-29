#!/bin/bash
#ori

LOG="$HOME/.config/polybar/ytmusic/autoplay.log"
POOL_FILE="/tmp/yt_artist_pool"
QUERY_SIGNAL="/tmp/ytsearch_query"

# Ensure clean states across execution sessions
rm -f "$QUERY_SIGNAL"
rm -f "$POOL_FILE"

get_prop() {
python3 - "$1" <<'PY'
import socket, json, sys
prop = sys.argv[1]
try:
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect("/tmp/mpvsocket")
    cmd = json.dumps({"command": ["get_property", prop]}) + "\n"
    s.sendall(cmd.encode())
    resp = s.recv(65536).decode()
    obj = json.loads(resp)
    print(obj.get("data", ""))
    s.close()
except:
    pass
PY
}

append_song() {
URL="$1"
python3 - "$URL" <<'PY'
import socket, json, sys
url = sys.argv[1]
try:
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect("/tmp/mpvsocket")
    cmd = json.dumps({"command": ["loadfile", url, "append"]}) + "\n"
    s.sendall(cmd.encode())
    s.close()
except:
    pass
PY
}

echo "$(date) REFORMED DISCOVERY ENGINE ONLINE" >> "$LOG"
LAST_APPEND_TIME=0

while true
do
    # 1. Listen for new search query signals from search.sh
    if [[ -f "$QUERY_SIGNAL" ]]; then
        ACTIVE_QUERY=$(cat "$QUERY_SIGNAL")
        rm -f "$QUERY_SIGNAL"
        
        echo "$(date) NEW STATION CREATED FOR: [$ACTIVE_QUERY]" >> "$LOG"
        
        # Pull 50 items. Use Python inline via yt-dlp to cleanly fall back 
        # from 'artist' to 'uploader', strip " - Topic", and drop garbage values.
        yt-dlp --flat-playlist \
            --print "%(artist,uploader)s" \
            "ytsearch50:$ACTIVE_QUERY - topic" 2>/dev/null | \
            sed -E 's/( - Topic| - topic| – Topic)//g' | \
            sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' | \
            grep -ivE '^(na|null|none|various artists|unknown|youtube)$' | \
            grep -v '^$' | \
            sort -u > "$POOL_FILE"
            
        echo "$(date) POOL COMPILED: $(wc -l < "$POOL_FILE") unique artists locked into rotation." >> "$LOG"
        LAST_APPEND_TIME=0
    fi

    # 2. Monitor mpv playback queue
    COUNT=$(get_prop playlist-count)
    POS=$(get_prop playlist-pos)

    if [[ -z "$COUNT" || -z "$POS" ]]; then
        sleep 3
        continue
    fi

    REMAINING=$((COUNT - POS - 1))

    # If the queue is on its last/current track, find the next song
    if [[ "$REMAINING" -le 0 ]]; then
        NOW=$(date +%s)

        # Rate limiting to prevent hammering YouTube's search on playback stutter
        if (( NOW - LAST_APPEND_TIME < 25 )); then
            sleep 3
            continue
        fi

        # Execute only if our dynamic pool has active artists
        if [[ -s "$POOL_FILE" ]]; then
            RANDOM_ARTIST=$(shuf -n 1 "$POOL_FILE")
            
            echo "$(date) SEEDING NEXT TRACK: Randomly selected artist [$RANDOM_ARTIST]" >> "$LOG"

            # Search the chosen artist. We append " - topic" to force official audio tracks.
            # Shuf grabs one video ID out of up to 20 results.
            VIDEO_ID=$(
                yt-dlp \
                    --flat-playlist \
                    --print "%(id)s" \
                    "ytsearch20:$RANDOM_ARTIST - topic" 2>/dev/null |
                shuf |
                head -1
            )

            if [[ -n "$VIDEO_ID" ]]; then
                URL="https://www.youtube.com/watch?v=$VIDEO_ID"
                echo "$(date) SUCCESS: Appending $URL ($RANDOM_ARTIST) to queue" >> "$LOG"
                append_song "$URL"
                LAST_APPEND_TIME=$NOW
            else
                echo "$(date) REJECTED: Could not grab track footprint for [$RANDOM_ARTIST]. Retrying next loop." >> "$LOG"
            fi
        else
            sleep 3
            continue
        fi
    fi

    sleep 3
done
