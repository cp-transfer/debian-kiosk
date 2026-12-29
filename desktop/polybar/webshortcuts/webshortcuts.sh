#!/usr/bin/env bash

set -u

DIR="$(dirname "$(readlink -f "$0")")"
CONFIG="$DIR/shortcuts.conf"

declare -A URL_BY_NAME
declare -A DOMAIN_BY_NAME

declare -a NAMES
declare -a MENU

# Detect Firefox through its window class
firefox_running() {
    wmctrl -lx | grep -qi 'firefox'
}

# Load shortcuts
while IFS='|' read -r name url domain || [[ -n "${name:-}" ]]; do
    [[ -z "${name//[[:space:]]/}" ]] && continue
    [[ "$name" == \#* ]] && continue

    NAMES+=("$name")
    URL_BY_NAME["$name"]="$url"
    DOMAIN_BY_NAME["$name"]="$domain"
    MENU+=("$name")
done < "$CONFIG"

# Show searchable menu
selected=$(
    printf '%s\n' "${MENU[@]}" |
        rofi -dmenu -i -matching fuzzy -p "Buscar"
) || exit 0

[[ -z "$selected" ]] && exit 0

# Find configured shortcut
url=""
domain=""

for name in "${NAMES[@]}"; do
    if [[ "$selected" == "$name" ]]; then
        url="${URL_BY_NAME[$name]}"
        domain="${DOMAIN_BY_NAME[$name]}"
        break
    fi
done

# Prepare destination
if [[ -n "$url" ]]; then
    target="$url"
else
    query=$(printf '%s' "$selected" | jq -sRr @uri)
    target="https://www.google.com/search?q=$query"
fi

# Read Firefox session and locate a matching tab
find_tab() {
    local search_domain="$1"

    /usr/bin/python3 - "$search_domain" <<'PY'
import json
import sys
import subprocess
from pathlib import Path
from urllib.parse import urlparse

import lz4.block

domains = [
    item.strip().lower()
    for item in sys.argv[1].split(",")
    if item.strip()
]
directory = (
    Path.home()
    / ".mozilla/firefox/cpcompany-kiosk/sessionstore-backups"
)

session = None

for filename in ("recovery.jsonlz4", "recovery.baklz4"):
    path = directory / filename

    try:
        data = path.read_bytes()

        if data.startswith(b"mozLz40\0"):
            data = lz4.block.decompress(data[8:])

        session = json.loads(data)
        break

    except (OSError, ValueError, json.JSONDecodeError):
        continue

if session is None:
    sys.exit(2)

windows = session.get("windows", [])

if not windows:
    sys.exit(2)

# Store workflow uses one Firefox window
window = windows[0]
tabs = window.get("tabs", [])
total_tabs = len(tabs)

try:
    selected = int(window.get("selected", 1))
except (TypeError, ValueError):
    selected = 1

# Get the actual active tab from Firefox's live window title
try:
    windows_output = subprocess.check_output(
        ["wmctrl", "-lx"], text=True
    )

    for line in windows_output.splitlines():
        fields = line.split(None, 3)

        if len(fields) != 4 or "firefox" not in fields[2].lower():
            continue

        live_title = fields[3].lower()

        for tab_number, tab in enumerate(tabs, 1):
            entries = tab.get("entries", [])

            try:
                index = int(tab.get("index", 1)) - 1
            except (TypeError, ValueError):
                continue

            if 0 <= index < len(entries):
                title = entries[index].get("title", "").strip().lower()

                if title and title in live_title:
                    selected = tab_number
                    break

        break

except (OSError, subprocess.SubprocessError):
    pass

if total_tabs == 0 or not (1 <= selected <= total_tabs):
    sys.exit(2)

for tab_number, tab in enumerate(tabs, 1):
    entries = tab.get("entries", [])

    try:
        index = int(tab.get("index", 1)) - 1
    except (TypeError, ValueError):
        continue

    if not (0 <= index < len(entries)):
        continue

    url = entries[index].get("url", "")
    hostname = (urlparse(url).hostname or "").lower()

    if any(
        hostname == domain or hostname.endswith("." + domain)
        for domain in domains
    ):
        print(tab_number, selected, total_tabs)
        sys.exit(0)

sys.exit(1)
PY
}

# Activate an existing tab if found
if [[ -n "$domain" ]] && firefox_running; then
    for attempt in 1 2 3; do
        if match="$(find_tab "$domain" 2>/dev/null)"; then
            read -r target_index selected_index total_tabs <<< "$match"
            echo "DEBUG: target=$target_index saved_active=$selected_index total=$total_tabs" >> ~/webshortcuts-debug.log
            break
        fi

        sleep 0.25
    done

    if [[ -n "${target_index:-}" ]]; then
        wmctrl -a firefox

        # Allow Firefox to receive keyboard input
        sleep 0.2

        # Calculate shortest navigation direction
        down=$(( (target_index - selected_index + total_tabs) % total_tabs ))
        up=$(( (selected_index - target_index + total_tabs) % total_tabs ))

        if (( down <= up )); then
            steps="$down"
            key="ctrl+Page_Down"
        else
            steps="$up"
            key="ctrl+Page_Up"
        fi

        if (( steps > 0 )); then
            xdotool key --clearmodifiers \
                --repeat "$steps" --delay 40 "$key"
        fi

        exit 0
    fi
fi

# Launch Firefox with startup protection
launch_target() {
    local destination="$1"
    local notification_id=""

    # Firefox already running: simply open a new tab
    if firefox_running; then
        firefox --new-tab "$destination" >/dev/null 2>&1 &
        return
    fi

    # Acquire exclusive startup lock
    exec 9>/tmp/polybar_firefox_start.lock

    if ! flock -n 9; then
        exit 0
    fi

    # Recheck after acquiring the lock
    if firefox_running; then
        firefox --new-tab "$destination" 9>&- >/dev/null 2>&1 &
        return
    fi

    # Persistent startup notification
    notification_id=$(notify-send -p -t 0 \
        "Iniciando Firefox..." \
        "Esperando a que Firefox esté listo")

    # Start Firefox
    firefox --new-tab "$destination" 9>&- >/dev/null 2>&1 &

    # Keep the lock until Firefox creates its window
    for i in {1..30}; do
        if firefox_running; then
            if [[ -n "$notification_id" ]]; then
                gdbus call --session \
                    --dest org.freedesktop.Notifications \
                    --object-path /org/freedesktop/Notifications \
                    --method org.freedesktop.Notifications.CloseNotification \
                    "$notification_id" >/dev/null 2>&1
            fi
            return
        fi
        sleep 0.5
    done

    # Startup timed out
    if [[ -n "$notification_id" ]]; then
        gdbus call --session \
            --dest org.freedesktop.Notifications \
            --object-path /org/freedesktop/Notifications \
            --method org.freedesktop.Notifications.CloseNotification \
            "$notification_id" >/dev/null 2>&1
    fi

    notify-send -t 5000 "Error al iniciar Firefox" \
        "No se detectó la ventana de Firefox."
}
launch_target "$target"
