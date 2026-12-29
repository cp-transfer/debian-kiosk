#!/bin/bash

POOL="/tmp/ytmusic_pool"
LOG="$HOME/.config/polybar/ytmusic/autoplay.log"
QUERY_SIGNAL="/tmp/ytsearch_query"

get_prop() {
python3 - "$1" <<'PY'
import socket,json,sys

try:
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect("/tmp/mpvsocket")

    cmd = json.dumps({
        "command": ["get_property", sys.argv[1]]
    }) + "\n"

    s.sendall(cmd.encode())
    resp = json.loads(s.recv(65536).decode())

    print(resp.get("data",""))
    s.close()
except:
    pass
PY
}

append_song() {
URL="$1"

python3 - "$URL" <<'PY'
import socket,json,sys

try:
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect("/tmp/mpvsocket")

    cmd = json.dumps({
        "command": ["loadfile", sys.argv[1], "append"]
    }) + "\n"

    s.sendall(cmd.encode())
    s.close()
except:
    pass
PY
}

build_pool() {

    TITLE=$(get_prop "media-title")

    [ -z "$TITLE" ] && return 1

    echo "$(date) BUILDING POOL FROM: [$TITLE]" >> "$LOG"

    ID=$(
        yt-dlp \
        --flat-playlist \
        --print "%(id)s" \
        "ytsearch1:$TITLE" 2>/dev/null |
        head -1
    )

    [ -z "$ID" ] && return 1

    yt-dlp \
        --flat-playlist \
        --print "%(id)s|%(title)s" \
        --playlist-end 30 \
        "https://www.youtube.com/watch?v=$ID&list=RD$ID" \
        > "$POOL" 2>/dev/null

    grep -Fv "$ID|" "$POOL" > /tmp/pool.tmp
    mv /tmp/pool.tmp "$POOL"

    echo "$(date) POOL CREATED: $(wc -l < "$POOL") songs" >> "$LOG"
}

play_random() {

    [ ! -s "$POOL" ] && return

    LINE=$(shuf -n1 "$POOL")

    ID="${LINE%%|*}"
    TITLE="${LINE#*|}"

    URL="https://www.youtube.com/watch?v=$ID"

    echo "$(date) QUEUING: $TITLE" >> "$LOG"

    append_song "$URL"

    grep -Fvx "$LINE" "$POOL" > /tmp/pool.tmp
    mv /tmp/pool.tmp "$POOL"

    echo "$(date) POOL REMAINING: $(wc -l < "$POOL")" >> "$LOG"
}

echo "$(date) RD AUTOPLAY ONLINE" >> "$LOG"

NEXT_QUEUED=0
LAST_POS=""

while true
do

    #
    # New user search detected
    #
    if [[ -f "$QUERY_SIGNAL" ]]; then

        echo "$(date) NEW SEARCH DETECTED" >> "$LOG"

        rm -f "$QUERY_SIGNAL"
        rm -f "$POOL"

        NEXT_QUEUED=0
        LAST_POS=""

        # Give mpv time to resolve the new search result
        sleep 3

        build_pool
    fi

    COUNT=$(get_prop "playlist-count")
    POS=$(get_prop "playlist-pos")
    TIME_LEFT=$(get_prop "time-remaining")

    [[ -z "$COUNT" || -z "$POS" ]] && {
        sleep 3
        continue
    }

    #
    # Rebuild exhausted pool
    #
    if [[ ! -s "$POOL" ]] || [[ $(wc -l < "$POOL") -le 1 ]]; then
        build_pool
    fi

    #
    # Song changed
    #
    if [[ "$POS" != "$LAST_POS" ]]; then

        NEXT_QUEUED=0
        LAST_POS="$POS"

        echo "$(date) TRACK ADVANCED POS=$POS" >> "$LOG"
    fi

    #
    # Queue one next track near end
    #
    if [[ "$NEXT_QUEUED" -eq 0 ]]; then

        SEC_LEFT=${TIME_LEFT%.*}

        if [[ -n "$SEC_LEFT" ]] && [[ "$SEC_LEFT" -le 30 ]]; then

            play_random

            NEXT_QUEUED=1

            echo "$(date) NEXT TRACK QUEUED ($SEC_LEFT sec left)" >> "$LOG"
        fi
    fi

    sleep 3

done
