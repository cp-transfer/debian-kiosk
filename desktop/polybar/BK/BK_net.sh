#!/bin/bash

LAN="enp1s0"
WIFI="wlo1"

CACHE_DIR="/tmp/polybar_net"
mkdir -p "$CACHE_DIR"

# --- Detect active interface ---
DEFAULT_IF=$(ip route show default 2>/dev/null | awk '{print $5}' | head -n1)

get_iface() {
  for IF in "$LAN" "$WIFI"; do
    if [ "$IF" = "$DEFAULT_IF" ] && [ -e "/sys/class/net/$IF/carrier" ]; then
      if [ "$(cat /sys/class/net/$IF/carrier)" = "1" ]; then
        echo "$IF"
        return
      fi
    fi
  done
  echo ""
}

IFACE=$(get_iface)

# --- If no active interface ---
if [ -z "$IFACE" ]; then
  echo "NET ◦ Desconectado"
  exit 0
fi

LABEL=$([ "$IFACE" = "$LAN" ] && echo "LAN" || echo "WIFI")

# --- Check IP ---
if ! ip -4 addr show "$IFACE" | grep -q "inet "; then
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

RX=$(cat "$RX_FILE")

if [ -f "$CACHE_FILE" ]; then
  PREV=$(cat "$CACHE_FILE")
  DIFF=$((RX - PREV))
  SPEED_KB=$((DIFF / 1024 / 2))
else
  SPEED_KB=0
fi

echo "$RX" > "$CACHE_FILE"

printf "%s %s %dKB/s\n" "$LABEL" "$DOT" "$SPEED_KB"
