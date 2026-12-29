#!/bin/bash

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
CHECK_SONG_MATCH=false
LAST_QUERY=""

while true
do
    # 1. Listen for new search query signals from search.sh
    if [[ -f "$QUERY_SIGNAL" ]]; then
        ACTIVE_QUERY=$(cat "$QUERY_SIGNAL")
        LAST_QUERY="$ACTIVE_QUERY"  # Preserve query for song matching later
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

        echo "$(date) INITIAL POOL COMPILED: $(wc -l < "$POOL_FILE") unique artists in rotation." >> "$LOG"
        LAST_APPEND_TIME=0
        CHECK_SONG_MATCH=true
    fi

    # 2. Monitor mpv playback queue
    COUNT=$(get_prop playlist-count)
    POS=$(get_prop playlist-pos)

    if [[ -z "$COUNT" || -z "$POS" ]]; then
        sleep 3
        continue
    fi

# 3. Dynamic Filtering: Match song title to query to lock the artist pool
    if [[ "$CHECK_SONG_MATCH" == "true" ]]; then
        # Clean up the search query to extract the absolute raw search term
        CLEANED_QUERY=$(echo "$LAST_QUERY" | sed -E 's/( - Topic| - topic| – Topic)//g' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
        
        # Give mpv a moment to resolve the real streaming metadata title if it's slow
        MEDIA_TITLE=""
        for retry in {1..4}; do
            MEDIA_TITLE=$(get_prop "media-title")
            # If it's empty, or looks like a raw URL, it's not fully ready yet
            if [[ -n "$MEDIA_TITLE" && "$MEDIA_TITLE" != http* ]]; then
                break
            fi
            sleep 1.5
        done
        
        if [[ -n "$MEDIA_TITLE" ]]; then
            # Convert both to lowercase for fuzzy string matching
            q_lower=$(echo "$CLEANED_QUERY" | tr '[:upper:]' '[:lower:]')
            t_lower=$(echo "$MEDIA_TITLE" | tr '[:upper:]' '[:lower:]')

            # --- DEBUG LOGGING ---
            echo "$(date) DEBUG: Original Query -> [$LAST_QUERY]" >> "$LOG"
            echo "$(date) DEBUG: Cleaned Query (q_lower) -> [$q_lower]" >> "$LOG"
            echo "$(date) DEBUG: MPV Media Title (t_lower) -> [$t_lower]" >> "$LOG"
            # ---------------------

            # Check if the cleaned query is a substring of the playing title
            if [[ "$t_lower" == *"$q_lower"* ]]; then
                # Grab the artist/uploader to perform the dynamic target lock
                CURRENT_ARTIST=$(get_prop "metadata/by-key/Artist")
                [[ -z "$CURRENT_ARTIST" ]] && CURRENT_ARTIST=$(get_prop "metadata/by-key/uploader")

                if [[ -n "$CURRENT_ARTIST" ]]; then
                    CURRENT_ARTIST=$(echo "$CURRENT_ARTIST" | sed -E 's/( - Topic| - topic| – Topic)//g' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
                    
                    # Wipe the broad pool and force it to be a 1-artist pool
                    echo "$CURRENT_ARTIST" > "$POOL_FILE"
                    echo "$(date) MATCH FOUND ($MEDIA_TITLE). Pool isolated to: [$CURRENT_ARTIST]" >> "$LOG"
                fi
            else
                echo "$(date) BROAD ROTATION MODE. Query [$CLEANED_QUERY] doesn't target song title [$MEDIA_TITLE]." >> "$LOG"
            fi
            # Turn off checking until the next explicit search signal
            CHECK_SONG_MATCH=false
        fi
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
