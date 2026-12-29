#!/bin/bash

set -Eeuo pipefail

if [[ "$EUID" -ne 0 ]]; then
    exec sudo bash "$0" "$@"
fi

TARGET="/usr/local/bin/yt-dlp"
TEMP="$(mktemp /tmp/yt-dlp.XXXXXX)"

cleanup() {
    rm -f "$TEMP"
}
trap cleanup EXIT

echo "========================================"
echo " INSTALLING / UPDATING yt-dlp"
echo "========================================"

for CMD in curl python3; do
    if ! command -v "$CMD" >/dev/null 2>&1; then
        echo "ERROR: Missing required command: $CMD"
        exit 1
    fi
done

if dpkg-query -W -f='\${Status}' yt-dlp 2>/dev/null | grep -q "install ok installed"; then
    echo "Removing Debian's yt-dlp package..."
    apt-get remove -y yt-dlp
fi

echo "Downloading latest stable yt-dlp..."
curl --fail --location --silent --show-error --retry 3 \
    --connect-timeout 15 --max-time 120 \
    "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp" \
    -o "$TEMP"

if [[ ! -s "$TEMP" ]]; then
    echo "ERROR: Downloaded file is empty."
    exit 1
fi

chmod 0755 "$TEMP"

NEW_VERSION="$("$TEMP" --version 2>/dev/null)" || {
    echo "ERROR: Downloaded yt-dlp failed validation."
    exit 1
}

if [[ ! "$NEW_VERSION" =~ ^[0-9]{4}\.[0-9]{2}\.[0-9]{2}$ ]]; then
    echo "ERROR: Unexpected yt-dlp version: $NEW_VERSION"
    exit 1
fi

install -o root -g root -m 0755 "$TEMP" "$TARGET"

INSTALLED_VERSION="$("$TARGET" --version)"
if [[ "$INSTALLED_VERSION" != "$NEW_VERSION" ]]; then
    echo "ERROR: Installed yt-dlp failed final verification."
    echo "Expected: $NEW_VERSION"
    echo "Got:      $INSTALLED_VERSION"
    exit 1
fi

echo
echo "yt-dlp installed successfully."
echo "Version:  $INSTALLED_VERSION"
echo "Location: $TARGET"
echo
