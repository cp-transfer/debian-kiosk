#!/bin/bash
set -Eeuo pipefail

KIOSK="/opt/kiosk"
DESKTOP="$KIOSK/desktop"
MANIFEST="$KIOSK/tools/manifest.list"
USER_HOME="/home/cpcompany"
CONFIG="$USER_HOME/.config"
LOCAL_SHARE="$USER_HOME/.local/share"

echo
echo "========================================"
echo " CP COMPANY - DESKTOP DEPLOY"
echo "========================================"
echo

if [[ "$EUID" -eq 0 || "$(id -un)" != "cpcompany" ]]; then
    echo "ERROR: Run deploy.sh as cpcompany, without sudo."
    exit 1
fi

[[ -d "$KIOSK" ]] || { echo "ERROR: Repository not found: $KIOSK"; exit 1; }
[[ -f "$MANIFEST" ]] || { echo "ERROR: Missing manifest: $MANIFEST"; exit 1; }
[[ -d "$USER_HOME" ]] || { echo "ERROR: Missing home directory: $USER_HOME"; exit 1; }

export HOME="$USER_HOME"

echo "User:     cpcompany"
echo "Home:     $HOME"
echo "Hostname: $(hostnamectl --static 2>/dev/null || hostname)"
echo

sudo -v || {
    echo "ERROR: cpcompany sudo access is unavailable. Run bootstrap and log in again."
    exit 1
}

# Restore repository read/execute access without changing tracked file modes.
sudo chmod -R a+rX "$KIOSK"
sudo find "$KIOSK" -type f -name '*.sh' -exec chmod a+rx {} +

# --------------------------------------------------
# REQUIRED PACKAGES
# --------------------------------------------------

echo "Checking required packages..."
missing_packages=()

while IFS= read -r package || [[ -n "$package" ]]; do
    [[ -z "$package" || "$package" =~ ^[[:space:]]*# ]] && continue
    if dpkg-query -W -f='\${Status}' "$package" 2>/dev/null | grep -q "install ok installed"; then
        echo "  OK       $package"
    else
        echo "  MISSING  $package"
        missing_packages+=("$package")
    fi
done < "$MANIFEST"

if [[ "\${#missing_packages[@]}" -gt 0 ]]; then
    echo
    echo "Installing missing packages..."
    sudo apt-get update
    sudo apt-get install -y "\${missing_packages[@]}"
else
    echo "All required packages are installed."
fi

# --------------------------------------------------
# INSTALLERS
# --------------------------------------------------

echo
echo "========================================"
echo " RUNNING INSTALLERS"
echo "========================================"

[[ -d "$KIOSK/installers" ]] || {
    echo "ERROR: Installers directory not found."
    exit 1
}

mapfile -t installers < <(
    find "$KIOSK/installers" -maxdepth 1 -type f -name '*.sh' -print | sort
)

[[ "\${#installers[@]}" -gt 0 ]] || {
    echo "ERROR: No installers found."
    exit 1
}

installer_error=0
for installer in "\${installers[@]}"; do
    echo
    echo "----------------------------------------"
    echo "Installer: $(basename "$installer")"
    echo "----------------------------------------"
    if bash "$installer"; then
        echo "  OK       $(basename "$installer")"
    else
        echo "  FAILED   $(basename "$installer")"
        installer_error=1
    fi
done

if [[ "$installer_error" -ne 0 ]]; then
    echo
    echo "ERROR: One or more installers failed."
    echo "Desktop configuration was not deployed."
    echo "No reboot will be performed."
    exit 1
fi

# --------------------------------------------------
# VALIDATE DESKTOP PACKAGE BEFORE COPYING
# --------------------------------------------------

declare -A COMPONENT_SOURCES=(
    ["openbox"]="$DESKTOP/openbox"
    ["polybar"]="$DESKTOP/polybar"
    ["conky"]="$DESKTOP/conky"
    ["remmina"]="$DESKTOP/remmina"
    ["remmina_profiles"]="$DESKTOP/remmina_profiles"
)

required_files=(
    "$DESKTOP/openbox/autostart"
    "$DESKTOP/polybar/config.ini"
    "$DESKTOP/polybar/ntfy_listener.sh"
    "$DESKTOP/polybar/bt-watch.sh"
    "$DESKTOP/polybar/ytmusic/yt_launcher.sh"
    "$DESKTOP/polybar/ytmusic/yt_autoplay.sh"
    "$DESKTOP/conky/conky-left.conf"
    "$DESKTOP/conky/conky-right.conf"
)

echo
echo "Checking packaged desktop files..."
desktop_error=0

for component in openbox polybar conky remmina remmina_profiles; do
    source="\${COMPONENT_SOURCES[$component]}"
    if [[ -d "$source" ]]; then
        echo "  OK       $source"
    else
        echo "  ERROR    Missing directory: $source"
        desktop_error=1
    fi
done

for file in "\${required_files[@]}"; do
    if [[ -f "$file" ]]; then
        echo "  OK       $file"
    else
        echo "  ERROR    Missing file: $file"
        desktop_error=1
    fi
done

if [[ "$desktop_error" -ne 0 ]]; then
    echo "ERROR: Desktop package validation failed. Nothing was copied."
    exit 1
fi

# --------------------------------------------------
# DEPLOY CONFIGURATION
# --------------------------------------------------

echo
echo "========================================"
echo " DEPLOYING DESKTOP"
echo "========================================"

mkdir -p "$CONFIG" "$LOCAL_SHARE"

for component in openbox polybar conky remmina remmina_profiles; do
    source="\${COMPONENT_SOURCES[$component]}"
    if [[ "$component" == "remmina_profiles" ]]; then
        destination="$LOCAL_SHARE/remmina"
    else
        destination="$CONFIG/$component"
    fi

    echo "Deploying: $component"
    echo "  From: $source"
    echo "  To:   $destination"

    # Overlay tracked configuration; preserve machine-local files and data.
    mkdir -p "$destination"
    cp -a "$source/." "$destination/"
done

# --------------------------------------------------
# RUNTIME SCRIPT PERMISSIONS
# --------------------------------------------------

runtime_scripts=(
    "$CONFIG/polybar/ntfy_listener.sh"
    "$CONFIG/polybar/bt-watch.sh"
    "$CONFIG/polybar/ytmusic/yt_launcher.sh"
    "$CONFIG/polybar/ytmusic/yt_autoplay.sh"
)

chmod +x "\${runtime_scripts[@]}"

# --------------------------------------------------
# FINAL VALIDATION
# --------------------------------------------------

echo
echo "========================================"
echo " FINAL VALIDATION"
echo "========================================"

validation_error=0
for script in "\${runtime_scripts[@]}"; do
    if [[ -x "$script" ]]; then
        echo "  OK       $script"
    else
        echo "  ERROR    Not executable: $script"
        validation_error=1
    fi
done

[[ -f "$CONFIG/openbox/autostart" ]] || {
    echo "ERROR: Openbox autostart missing."
    validation_error=1
}
[[ -f "$CONFIG/polybar/config.ini" ]] || {
    echo "ERROR: Polybar config missing."
    validation_error=1
}
[[ -d "$LOCAL_SHARE/remmina" ]] || {
    echo "ERROR: Remmina profiles directory missing."
    validation_error=1
}

if [[ "$validation_error" -ne 0 ]]; then
    echo "ERROR: Deployment validation failed."
    echo "No reboot will be performed."
    exit 1
fi

echo
echo "========================================"
echo " DEPLOYMENT COMPLETE"
echo "========================================"
echo
echo "Packages, installers and desktop configuration validated."
echo "No automatic reboot is required."
echo "Log out and log back in to start the deployed Openbox configuration."
echo
