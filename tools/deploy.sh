#!/bin/bash

set -u

KIOSK="/opt/kiosk"
DESKTOP="$KIOSK/desktop"
CONFIG="$HOME/.config"
MANIFEST="$KIOSK/tools/manifest.list"

echo
echo "========================================"
echo " CP COMPANY - DESKTOP DEPLOY"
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


# --------------------------------------------------
# RESTORE KIOSK PERMISSIONS
# --------------------------------------------------

echo "Restoring kiosk permissions..."

if ! sudo chmod -R a+rX "$KIOSK"; then
    echo "ERROR: Could not restore kiosk permissions."
    exit 1
fi

if ! sudo find "$KIOSK" -type f -name '*.sh' -exec chmod a+rx {} +; then
    echo "ERROR: Could not make shell scripts executable."
    exit 1
fi

echo "  OK       Directory and file permissions"
echo "  OK       Shell scripts executable"
echo

# --------------------------------------------------
# CHECK REQUIRED PACKAGES
# --------------------------------------------------

echo "Checking required packages..."
echo

missing_packages=()
failed_packages=()

while IFS= read -r package; do

    # Ignore empty lines and comments
    [[ -z "$package" ]] && continue
    [[ "$package" =~ ^[[:space:]]*# ]] && continue

    if dpkg-query -W -f='${Status}' "$package" 2>/dev/null \
        | grep -q "install ok installed"; then

        echo "  OK       $package"

    else

        echo "  MISSING  $package"
        missing_packages+=("$package")

    fi

done < "$MANIFEST"

echo


# --------------------------------------------------
# INSTALL MISSING PACKAGES
# --------------------------------------------------

if [[ "${#missing_packages[@]}" -gt 0 ]]; then

    echo "========================================"
    echo " INSTALLING MISSING PACKAGES"
    echo "========================================"
    echo

    echo "Missing packages: ${#missing_packages[@]}"
    echo

    if ! sudo apt-get update; then

        echo
        echo "ERROR: apt-get update failed."
        echo "Deployment aborted."
        exit 1

    fi

    for package in "${missing_packages[@]}"; do

        echo
        echo "----------------------------------------"
        echo "Installing: $package"
        echo "----------------------------------------"

        if sudo apt-get install -y "$package"; then

            echo "  OK       $package"

        else

            echo "  FAILED   $package"
            failed_packages+=("$package")

        fi

    done

else

    echo "All required packages are already installed."

fi

echo


# --------------------------------------------------
# STOP IF PACKAGE INSTALLATION FAILED
# --------------------------------------------------

if [[ "${#failed_packages[@]}" -gt 0 ]]; then

    echo "========================================"
    echo " PACKAGE INSTALLATION FAILED"
    echo "========================================"
    echo

    echo "The following packages failed:"
    echo

    for package in "${failed_packages[@]}"; do
        echo "  FAILED   $package"
    done

    echo
    echo "Deployment aborted."
    echo "No reboot will be performed."
    echo

    exit 1

fi


# --------------------------------------------------
# RUN OPTIONAL INSTALLERS
# --------------------------------------------------

echo "========================================"
echo " RUNNING INSTALLERS"
echo "========================================"
echo

installer_error=0

if [[ -d "$KIOSK/installers" ]]; then

    while IFS= read -r installer; do

        echo
        echo "----------------------------------------"
        echo "Installer: $(basename "$installer")"
        echo "----------------------------------------"

        if "$installer"; then

            echo "  OK       $(basename "$installer")"

        else

            echo "  FAILED   $(basename "$installer")"
            installer_error=1

        fi

    done < <(find "$KIOSK/installers" -maxdepth 1 -type f -name '*.sh' -print | sort)

else

    echo "No installers directory found."
    echo "Skipping optional installers."

fi

echo


# --------------------------------------------------
# STOP IF AN INSTALLER FAILED
# --------------------------------------------------

if [[ "$installer_error" -ne 0 ]]; then

    echo "========================================"
    echo " INSTALLER ERROR"
    echo "========================================"
    echo

    echo "One or more installers failed."
    echo "Deployment aborted."
    echo "No reboot will be performed."
    echo

    exit 1

fi


# --------------------------------------------------
# CHECK DESKTOP PACKAGE
# --------------------------------------------------

declare -A COMPONENTS=(
    ["openbox"]="$CONFIG/openbox"
    ["polybar"]="$CONFIG/polybar"
    ["conky"]="$CONFIG/conky"
    ["remmina"]="$CONFIG/remmina"
    ["remmina_profiles"]="$HOME/.local/share/remmina"
)

echo "========================================"
echo " CHECKING DESKTOP PACKAGE"
echo "========================================"
echo

desktop_error=0

for component in "${!COMPONENTS[@]}"; do

    source="$DESKTOP/$component"

    if [[ ! -d "$source" ]]; then

        echo "  ERROR    Missing:"
        echo "           $source"

        desktop_error=1

    else

        echo "  OK       $source"

    fi

done

echo


# --------------------------------------------------
# CHECK DESKTOP RUNTIME FILES
# --------------------------------------------------

if [[ "$desktop_error" -eq 0 ]]; then

    echo "Checking desktop runtime files..."
    echo

    required_files=(
        "$DESKTOP/openbox/autostart"
        "$DESKTOP/openbox/start-desktop.sh"
        "$DESKTOP/polybar/config.ini"
        "$DESKTOP/polybar/ntfy_listener.sh"
        "$DESKTOP/polybar/bt-watch.sh"
        "$DESKTOP/polybar/ytmusic/yt_launcher.sh"
        "$DESKTOP/polybar/ytmusic/yt_autoplay.sh"
        "$DESKTOP/conky/conky-left.conf"
        "$DESKTOP/conky/conky-right.conf"
    )

    for file in "${required_files[@]}"; do

        if [[ -f "$file" ]]; then

            echo "  OK       $file"

        else

            echo "  ERROR    Missing:"
            echo "           $file"

            desktop_error=1

        fi

    done

    echo

fi


# --------------------------------------------------
# DEPLOY DESKTOP CONFIGURATION
# --------------------------------------------------

if [[ "$desktop_error" -ne 0 ]]; then

    echo "========================================"
    echo " DESKTOP PACKAGE INVALID"
    echo "========================================"
    echo

    echo "Desktop configuration will NOT be deployed."
    echo "Deployment aborted."
    echo "No reboot will be performed."
    echo

    exit 1

fi


echo "========================================"
echo " DEPLOYING DESKTOP"
echo "========================================"
echo

for component in "${!COMPONENTS[@]}"; do

    source="$DESKTOP/$component"
    destination="${COMPONENTS[$component]}"

    echo "Deploying: $component"
    echo "  From: $source"
    echo "  To:   $destination"

    rm -rf "$destination"
    mkdir -p "$destination"

    cp -a "$source/." "$destination"

    echo "  OK       $component"
    echo

done


# --------------------------------------------------
# MAKE DESKTOP SCRIPTS EXECUTABLE
# --------------------------------------------------

echo "Setting executable permissions..."

chmod +x \
    "$CONFIG/openbox/start-desktop.sh" \
    "$CONFIG/polybar/ntfy_listener.sh" \
    "$CONFIG/polybar/bt-watch.sh" \
    "$CONFIG/polybar/ytmusic/yt_launcher.sh" \
    "$CONFIG/polybar/ytmusic/yt_autoplay.sh"

echo "  OK       Desktop scripts"
echo


# --------------------------------------------------
# FINAL VALIDATION
# --------------------------------------------------

echo "========================================"
echo " FINAL VALIDATION"
echo "========================================"
echo

validation_error=0

if [[ ! -x "$CONFIG/openbox/start-desktop.sh" ]]; then
    echo "  ERROR    start-desktop.sh is not executable"
    validation_error=1
else
    echo "  OK       start-desktop.sh"
fi

if [[ ! -x "$CONFIG/polybar/ntfy_listener.sh" ]]; then
    echo "  ERROR    ntfy_listener.sh is not executable"
    validation_error=1
else
    echo "  OK       ntfy_listener.sh"
fi

if [[ ! -x "$CONFIG/polybar/bt-watch.sh" ]]; then
    echo "  ERROR    bt-watch.sh is not executable"
    validation_error=1
else
    echo "  OK       bt-watch.sh"
fi

if [[ ! -x "$CONFIG/polybar/ytmusic/yt_launcher.sh" ]]; then
    echo "  ERROR    yt_launcher.sh is not executable"
    validation_error=1
else
    echo "  OK       yt_launcher.sh"
fi

if [[ ! -x "$CONFIG/polybar/ytmusic/yt_autoplay.sh" ]]; then
    echo "  ERROR    yt_autoplay.sh is not executable"
    validation_error=1
else
    echo "  OK       yt_autoplay.sh"
fi

echo


# --------------------------------------------------
# ABORT IF FINAL VALIDATION FAILED
# --------------------------------------------------

if [[ "$validation_error" -ne 0 ]]; then

    echo "========================================"
    echo " VALIDATION FAILED"
    echo "========================================"
    echo

    echo "Deployment is incomplete."
    echo "No reboot will be performed."
    echo

    exit 1

fi


# --------------------------------------------------
# COMPLETE
# --------------------------------------------------

echo "========================================"
echo " DEPLOYMENT COMPLETE"
echo "========================================"
echo

echo "  OK       Required packages"
echo "  OK       Installers"
echo "  OK       Desktop configuration"
echo "  OK       Runtime scripts"
echo "  OK       Final validation"

echo
echo "All deployment tasks completed successfully."
echo
echo "Rebooting system..."
echo

systemctl reboot
