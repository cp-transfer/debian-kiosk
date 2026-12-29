#!/bin/bash
set -Eeuo pipefail

KIOSK="/opt/kiosk"
DESKTOP="$KIOSK/desktop"
MANIFEST="$KIOSK/tools/manifest.list"
USER_HOME="/home/cpcompany"

echo
echo "========================================"
echo " CP COMPANY - DESKTOP EXPORT"
echo "========================================"
echo

if [[ "$EUID" -eq 0 || "$(id -un)" != "cpcompany" ]]; then
    echo "ERROR: Run export.sh directly as cpcompany, without sudo."
    exit 1
fi

[[ -d "$KIOSK" ]] || { echo "ERROR: Repository not found: $KIOSK"; exit 1; }
[[ -f "$MANIFEST" ]] || { echo "ERROR: Missing manifest: $MANIFEST"; exit 1; }

echo "Checking required packages..."
manifest_error=0
while IFS= read -r package || [[ -n "$package" ]]; do
    [[ -z "$package" || "$package" =~ ^[[:space:]]*# ]] && continue
    if dpkg-query -W -f='\${Status}' "$package" 2>/dev/null | grep -q "install ok installed"; then
        echo "  OK       $package"
    else
        echo "  MISSING  $package"
        manifest_error=1
    fi
done < "$MANIFEST"

if [[ "$manifest_error" -ne 0 ]]; then
    echo "ERROR: Install missing manifest packages before exporting."
    exit 1
fi

declare -A COMPONENTS=(
    ["openbox"]="$USER_HOME/.config/openbox"
    ["polybar"]="$USER_HOME/.config/polybar"
    ["conky"]="$USER_HOME/.config/conky"
    ["remmina"]="$USER_HOME/.config/remmina"
    ["remmina_profiles"]="$USER_HOME/.local/share/remmina"
)

echo
echo "Checking complete runtime directories..."
for component in openbox polybar conky remmina remmina_profiles; do
    source="\${COMPONENTS[$component]}"
    [[ -d "$source" ]] || {
        echo "ERROR: Missing source directory: $source"
        exit 1
    }
    echo "  OK       $source"
done

echo
echo "Exporting complete runtime directories..."
mkdir -p "$DESKTOP"

for component in openbox polybar conky remmina remmina_profiles; do
    source="\${COMPONENTS[$component]}"
    destination="$DESKTOP/$component"
    echo "Exporting: $component"
    echo "  From: $source"
    echo "  To:   $destination"

    # Replace only the packaged copy; never modify live configuration.
    rm -rf "$destination"
    mkdir -p "$destination"
    cp -a "$source/." "$destination/"
done

echo
echo "========================================"
echo " EXPORT COMPLETE"
echo "========================================"
echo
echo "Validated manifest: $(basename "$MANIFEST")"
echo "Desktop package:"
find "$DESKTOP" -maxdepth 2 -print | sort
echo
echo "Live configuration was not modified."
