#!/bin/bash

CACHE_DIR="/tmp/polybar_net"
mkdir -p "$CACHE_DIR"

# --- Detect active interface ---
IFACE=$(ip route show default 2>/dev/null | awk 'NR==1 {print $5}')

# --- If no default interface ---
if [ -z "$IFACE" ] || [ ! -d "/sys/class/net/$IFACE" ]; then
    echo "NET ◦ Desconectado"
    exit 0
fi

# --- Check physical link ---
if [ -e "/sys/class/net/$IFACE/carrier" ]; then
    CARRIER=$(cat "/sys/class/net/$IFACE/carrier" 2>/dev/null)
    if [ "$CARRIER" != "1" ]; then
        echo "NET ◦ Desconectado"
        exit 0
    fi
fi

# --- Detect LAN / WIFI automatically ---
if [ -d "/sys/class/net/$IFACE/wireless" ]; then
    LABEL="WIFI"
else
    LABEL="LAN"
fi

# --- Check IP ---
if ! ip -4 addr show "$IFACE" 2>/dev/null | grep -q "inet "; then
    echo "$LABEL ◦ Sin IP"
    exit 0
fi

# --- Connectivity check (cached) ---
PING_CACHE="$CACHE_DIR/ping"
NOW=$(date +%s)

STATUS=0

if [ -f "$PING_CACHE" ]; then
    LAST=$(cut -d' ' -f1 "$PING_CACHE")
    STATUS=$(cut -d' ' -f2 "$PING_CACHE")
else
    LAST=0
fi

if [ $((NOW - LAST)) -ge 5 ]; then
    if ping -c 1 -W 1 1.1.1.1 >/dev/null 2>&1; then
        STATUS=1
    else
        STATUS=0
    fi

    echo "$NOW $STATUS" > "$PING_CACHE"
fi

DOT=$([ "$STATUS" -eq 1 ] && echo "●" || echo "○")

# --- Speed ---
RX_FILE="/sys/class/net/$IFACE/statistics/rx_bytes"
CACHE_FILE="$CACHE_DIR/${IFACE}_rx"

if [ ! -r "$RX_FILE" ]; then
    echo "$LABEL $DOT 0KB/s"
    exit 0
fi

RX=$(cat "$RX_FILE")

if [ -f "$CACHE_FILE" ]; then
    PREV=$(cat "$CACHE_FILE")
    DIFF=$((RX - PREV))

    # Prevent negative values if interface/counter changed
    if [ "$DIFF" -lt 0 ]; then
        DIFF=0
    fi

    SPEED_KB=$((DIFF / 1024 / 2))
else
    SPEED_KB=0
fi

echo "$RX" > "$CACHE_FILE"

printf "%s %s %dKB/s\n" "$LABEL" "$DOT" "$SPEED_KB"
