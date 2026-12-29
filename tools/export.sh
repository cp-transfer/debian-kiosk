#!/bin/bash

set -e

KIOSK="/opt/kiosk"
DESKTOP="$KIOSK/desktop"
MANIFEST="$KIOSK/tools/manifest.list"

echo
echo "========================================"
echo " CP COMPANY - DESKTOP EXPORT"
echo "========================================"
echo

# --------------------------------------------------
# CHECK MANIFEST
# --------------------------------------------------

if [[ ! -f "$MANIFEST" ]]; then
    echo "ERROR: Missing package manifest:"
    echo "       $MANIFEST"
    exit 1
fi

echo "Checking package manifest..."
echo

manifest_error=0

while IFS= read -r package; do

    # Ignore empty lines and comments
    [[ -z "$package" ]] && continue
    [[ "$package" =~ ^[[:space:]]*# ]] && continue

    if dpkg-query -W -f='${Status}' "$package" 2>/dev/null \
        | grep -q "install ok installed"; then

        echo "  OK       $package"

    else

        echo "  MISSING  $package"
        manifest_error=1

    fi

done < "$MANIFEST"

echo

echo

if [[ "$manifest_error" -ne 0 ]]; then

    echo "========================================"
    echo " MANIFEST VALIDATION FAILED"
    echo "========================================"
    echo
    echo "One or more required packages are missing"
    echo "from the development machine."
    echo
    echo "Install the missing packages first,"
    echo "then run export again."
    echo

    exit 1
fi

echo "All manifest packages are installed."
echo


# --------------------------------------------------
# CHECK DESKTOP SOURCE DIRECTORIES
# --------------------------------------------------

declare -A COMPONENTS=(
    ["openbox"]="$HOME/.config/openbox"
    ["polybar"]="$HOME/.config/polybar"
    ["conky"]="$HOME/.config/conky"
    ["remmina"]="$HOME/.config/remmina"
    ["remmina_profiles"]="$HOME/.local/share/remmina"
)

echo "Checking desktop source directories..."
echo

for component in "${!COMPONENTS[@]}"; do

    source="${COMPONENTS[$component]}"

    if [[ ! -d "$source" ]]; then

        echo "ERROR: Missing source directory:"
        echo "       $source"
        exit 1

    fi

    echo "  OK  $source"

done

echo


# --------------------------------------------------
# EXPORT DESKTOP CONFIGURATION
# --------------------------------------------------

echo "Creating desktop package..."
echo

mkdir -p "$DESKTOP"

for component in "${!COMPONENTS[@]}"; do

    source="${COMPONENTS[$component]}"
    destination="$DESKTOP/$component"

    echo "Exporting: $component"
    echo "  From: $source"
    echo "  To:   $destination"

    # This only touches the package copy.
    # It never touches the runtime configuration.
    rm -rf "$destination"
    mkdir -p "$destination"

    cp -a "$source/." "$destination/"

done

echo


# --------------------------------------------------
# SUMMARY
# --------------------------------------------------

echo "========================================"
echo " EXPORT COMPLETE"
echo "========================================"
echo

echo "Validated manifests:"
for manifest in "$MANIFESTS"/*.list; do
    [[ -f "$manifest" ]] || continue
    echo "  $(basename "$manifest")"
done

echo
echo "Desktop package:"
find "$DESKTOP" -maxdepth 2 -print | sort

echo
echo "Done."
