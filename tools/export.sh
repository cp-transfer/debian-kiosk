#!/bin/bash

set -Eeuo pipefail

# ============================================================
# CP COMPANY - DESKTOP CONFIGURATION EXPORT
#
# Copies the development machine's desktop configuration
# into the kiosk repository.
#
# This script does not install or validate Debian packages.
# It does not modify the active desktop configuration.
# ============================================================

KIOSK="/opt/kiosk"
DESKTOP="$KIOSK/desktop"

# ------------------------------------------------------------
# OUTPUT
# ------------------------------------------------------------

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

ok() {
    echo -e "${GREEN}[✓] $1${NC}"
}

fail() {
    echo -e "${RED}[✗] $1${NC}"
    exit 1
}

# ------------------------------------------------------------
# CHECK PROJECT DIRECTORY
# ------------------------------------------------------------

echo
echo "============================================================"
echo "              CP COMPANY - DESKTOP EXPORT"
echo "============================================================"
echo

if [ ! -d "$KIOSK" ]; then
    fail "Kiosk project directory not found: $KIOSK"
fi

# ------------------------------------------------------------
# SOURCE / DESTINATION MAPPINGS
# ------------------------------------------------------------

COMPONENTS=(
    "openbox"
    "polybar"
    "conky"
    "remmina"
    "remmina_profiles"
)

component_source() {
    case "$1" in
        openbox)          echo "$HOME/.config/openbox" ;;
        polybar)          echo "$HOME/.config/polybar" ;;
        conky)            echo "$HOME/.config/conky" ;;
        remmina)          echo "$HOME/.config/remmina" ;;
        remmina_profiles) echo "$HOME/.local/share/remmina" ;;
        *) return 1 ;;
    esac
}

# ------------------------------------------------------------
# VALIDATE SOURCE DIRECTORIES
# ------------------------------------------------------------

echo "Checking desktop source directories..."
echo

SOURCE_ERROR=0

for component in "${COMPONENTS[@]}"; do

    source="$(component_source "$component")"

    if [ -d "$source" ]; then
        ok "$source"
    else
        echo "ERROR: Missing source directory:"
        echo "       $source"
        SOURCE_ERROR=1
    fi

done

if [ "$SOURCE_ERROR" -ne 0 ]; then
    fail "Export cancelled. One or more source directories are missing."
fi

# ------------------------------------------------------------
# EXPORT DESKTOP CONFIGURATION
# ------------------------------------------------------------

echo
echo "Exporting desktop configuration..."
echo

mkdir -p "$DESKTOP"

EXPORT_ERROR=0

for component in "${COMPONENTS[@]}"; do

    source="$(component_source "$component")"
    destination="$DESKTOP/$component"

    echo "----------------------------------------"
    echo "Component: $component"
    echo "From:      $source"
    echo "To:        $destination"
    echo "----------------------------------------"

    if rm -rf "$destination" \
        && mkdir -p "$destination" \
        && cp -a "$source/." "$destination/"; then

        ok "$component exported"

    else

        echo "ERROR: Failed to export $component"
        EXPORT_ERROR=1

    fi

    echo

done

if [ "$EXPORT_ERROR" -ne 0 ]; then
    fail "One or more desktop components could not be exported."
fi

# ------------------------------------------------------------
# FINAL SUMMARY
# ------------------------------------------------------------

echo
echo "============================================================"
echo "                  EXPORT COMPLETE"
echo "============================================================"
echo

ok "Openbox configuration exported"
ok "Polybar configuration exported"
ok "Conky configuration exported"
ok "Remmina configuration exported"
ok "Remmina profiles exported"

echo
echo "Desktop package:"
find "$DESKTOP" -maxdepth 2 -print | sort

echo
echo "Export completed successfully."
echo
