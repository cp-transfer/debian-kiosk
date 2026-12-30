#!/bin/bash

set -Eeuo pipefail

# ============================================================
# CP COMPANY - KIOSK DEPLOYMENT
#
# Must be executed as cpcompany.
#
# Successful steps are saved and skipped on subsequent runs.
# Failed steps are retried.
# The system reboots only when all required steps succeed.
# ============================================================

# ------------------------------------------------------------
# PATHS
# ------------------------------------------------------------

KIOSK="/opt/kiosk"
DESKTOP="$KIOSK/desktop"
MANIFEST="$KIOSK/tools/manifest.list"

CONFIG="$HOME/.config"
LOCAL_SHARE="$HOME/.local/share"

STATE_DIR="$HOME/.local/state/kiosk-deploy"
STATE_FILE="$STATE_DIR/completed.list"
FINGERPRINT_FILE="$STATE_DIR/fingerprint"
LOG_DIR="$STATE_DIR/logs"

# ------------------------------------------------------------
# COLORS / OUTPUT
# ------------------------------------------------------------

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

msg() {
    echo
    echo -e "${BLUE}==> $1${NC}"
}

ok() {
    echo -e "${GREEN}[✓] $1${NC}"
}

skip() {
    echo -e "${YELLOW}[SKIP] $1${NC}"
}

fail_msg() {
    echo -e "${RED}[✗] $1${NC}"
}

# ------------------------------------------------------------
# RESULTS
# ------------------------------------------------------------

declare -a RESULT_LABELS=()
declare -a RESULT_STATUSES=()
declare -a RESULT_DETAILS=()

add_result() {
    RESULT_LABELS+=("$1")
    RESULT_STATUSES+=("$2")
    RESULT_DETAILS+=("${3:-}")
}

HAS_FAILURES=0

# ------------------------------------------------------------
# BASIC REQUIREMENTS
# ------------------------------------------------------------

if [ "$EUID" -eq 0 ]; then
    echo "ERROR: Do not run deployment as root."
    echo "Run it as cpcompany:"
    echo "  /opt/kiosk/tools/deploy.sh"
    exit 1
fi

if [ "$(id -un)" != "cpcompany" ]; then
    echo "ERROR: This deployment must be run as cpcompany."
    exit 1
fi

if [ ! -d "$KIOSK" ]; then
    echo "ERROR: Kiosk directory not found: $KIOSK"
    exit 1
fi

if [ ! -f "$MANIFEST" ]; then
    echo "ERROR: Package manifest not found: $MANIFEST"
    exit 1
fi

if ! command -v sudo >/dev/null 2>&1; then
    echo "ERROR: sudo is not installed."
    echo "Run the bootstrap again or install sudo."
    exit 1
fi

# ------------------------------------------------------------
# STATE DIRECTORY
# ------------------------------------------------------------

mkdir -p "$STATE_DIR" "$LOG_DIR"
chmod 700 "$STATE_DIR" "$LOG_DIR"

touch "$STATE_FILE"

# ------------------------------------------------------------
# DEPLOYMENT FINGERPRINT
# ------------------------------------------------------------

msg "Checking deployment revision..."

FINGERPRINT="$(
    {
        sha256sum "$KIOSK/tools/deploy.sh" "$MANIFEST"

        for source_dir in "$KIOSK/installers" "$DESKTOP"; do
            if [ -d "$source_dir" ]; then
                find "$source_dir" -type f -print0
            fi
        done | sort -z | xargs -0 -r sha256sum

    } | sha256sum | awk '{print $1}'
)"

OLD_FINGERPRINT=""

if [ -f "$FINGERPRINT_FILE" ]; then
    OLD_FINGERPRINT="$(cat "$FINGERPRINT_FILE")"
fi

if [ "$FINGERPRINT" != "$OLD_FINGERPRINT" ]; then

    if [ -n "$OLD_FINGERPRINT" ]; then
        warn_message="Deployment files changed. Previous success records will be reset."
        echo -e "${YELLOW}[!] $warn_message${NC}"
    else
        echo "Starting a new deployment record."
    fi

    : > "$STATE_FILE"
    printf '%s\n' "$FINGERPRINT" > "$FINGERPRINT_FILE"

else
    echo "Deployment files match the previous run."
    echo "Previous successful steps will be skipped."
fi

# ------------------------------------------------------------
# STATE HELPERS
# ------------------------------------------------------------

is_done() {
    local key="$1"
    grep -Fqx -- "$key" "$STATE_FILE"
}

mark_done() {
    local key="$1"

    if ! is_done "$key"; then
        printf '%s\n' "$key" >> "$STATE_FILE"
    fi
}

clear_done() {
    local key="$1"
    local temporary

    temporary="$(mktemp)"

    grep -Fvx -- "$key" "$STATE_FILE" > "$temporary" || true
    mv "$temporary" "$STATE_FILE"
}

package_installed() {
    local package="$1"

    dpkg-query -W -f='${Status}' "$package" 2>/dev/null \
        | grep -q "install ok installed"
}

# ------------------------------------------------------------
# RESTORE SOURCE PERMISSIONS
# ------------------------------------------------------------

msg "Checking kiosk source permissions..."

if sudo chmod -R a+rX "$KIOSK" \
    && sudo find "$KIOSK" -type f -name '*.sh' -exec chmod a+rx {} +; then

    ok "Kiosk source permissions validated"
    add_result "Source permissions" "OK"

else

    fail_msg "Could not restore kiosk source permissions"
    add_result "Source permissions" "FAILED" "sudo chmod/find failed"
    HAS_FAILURES=1

fi

# ------------------------------------------------------------
# CHECK DESKTOP SOURCE PACKAGE
# ------------------------------------------------------------

msg "Checking desktop configuration sources..."

COMPONENTS=(
    "openbox"
    "polybar"
    "conky"
    "remmina"
    "remmina_profiles"
)

component_source() {
    case "$1" in
        openbox)          echo "$DESKTOP/openbox" ;;
        polybar)          echo "$DESKTOP/polybar" ;;
        conky)            echo "$DESKTOP/conky" ;;
        remmina)          echo "$DESKTOP/remmina" ;;
        remmina_profiles) echo "$DESKTOP/remmina_profiles" ;;
        *) return 1 ;;
    esac
}

component_destination() {
    case "$1" in
        openbox)          echo "$CONFIG/openbox" ;;
        polybar)          echo "$CONFIG/polybar" ;;
        conky)            echo "$CONFIG/conky" ;;
        remmina)          echo "$CONFIG/remmina" ;;
        remmina_profiles) echo "$LOCAL_SHARE/remmina" ;;
        *) return 1 ;;
    esac
}

DESKTOP_SOURCE_ERROR=0

for component in "${COMPONENTS[@]}"; do
    source="$(component_source "$component")"

    if [ -d "$source" ]; then
        ok "$source"
    else
        fail_msg "Missing desktop source: $source"
        DESKTOP_SOURCE_ERROR=1
    fi
done

REQUIRED_FILES=(
    "$DESKTOP/openbox/autostart"
    "$DESKTOP/polybar/config.ini"
    "$DESKTOP/polybar/ntfy_listener.sh"
    "$DESKTOP/polybar/bt-watch.sh"
    "$DESKTOP/polybar/ytmusic/yt_launcher.sh"
    "$DESKTOP/polybar/ytmusic/yt_autoplay.sh"
    "$DESKTOP/conky/conky-left.conf"
    "$DESKTOP/conky/conky-right.conf"
)

for file in "${REQUIRED_FILES[@]}"; do
    if [ -f "$file" ]; then
        ok "$file"
    else
        fail_msg "Missing required desktop file: $file"
        DESKTOP_SOURCE_ERROR=1
    fi
done

if [ "$DESKTOP_SOURCE_ERROR" -ne 0 ]; then
    add_result "Desktop source package" "FAILED" "One or more source directories/files are missing"
    HAS_FAILURES=1
else
    add_result "Desktop source package" "OK"
fi

# ------------------------------------------------------------
# INSTALL REQUIRED APT PACKAGES
# ------------------------------------------------------------

PACKAGE_FAILURE=0

if [ "$HAS_FAILURES" -eq 0 ]; then

    msg "Checking required Debian packages..."

    MISSING_PACKAGES=()

    while IFS= read -r package || [ -n "$package" ]; do

        [[ -z "$package" ]] && continue
        [[ "$package" =~ ^[[:space:]]*# ]] && continue

        key="package:$package"

        if package_installed "$package"; then
            mark_done "$key"
            skip "$package (already installed)"
        else
            clear_done "$key"
            MISSING_PACKAGES+=("$package")
            echo "  MISSING: $package"
        fi

    done < "$MANIFEST"

    if [ "${#MISSING_PACKAGES[@]}" -eq 0 ]; then

        ok "All required packages are installed"
        add_result "Required Debian packages" "OK" "Already installed"

    else

        msg "Installing missing Debian packages..."

        if ! sudo -v; then
            fail_msg "sudo authentication failed"
            add_result "Required Debian packages" "FAILED" "sudo authentication failed"
            PACKAGE_FAILURE=1
        elif ! sudo apt-get update; then
            fail_msg "apt-get update failed"
            add_result "Required Debian packages" "FAILED" "apt-get update failed"
            PACKAGE_FAILURE=1
        else

            for package in "${MISSING_PACKAGES[@]}"; do

                key="package:$package"

                echo
                echo "----------------------------------------"
                echo "Installing package: $package"
                echo "----------------------------------------"

                if sudo apt-get install -y "$package"; then
                    mark_done "$key"
                    ok "$package"
                else
                    fail_msg "$package installation failed"
                    add_result "Package: $package" "FAILED" "apt-get install failed"
                    PACKAGE_FAILURE=1
                fi

            done

            if [ "$PACKAGE_FAILURE" -eq 0 ]; then
                add_result "Required Debian packages" "OK" "Missing packages installed"
            else
                add_result "Required Debian packages" "FAILED" "One or more packages failed"
            fi

        fi

    fi

else

    add_result "Required Debian packages" "NOT RUN" "Desktop source preflight failed"
    PACKAGE_FAILURE=1

fi

if [ "$PACKAGE_FAILURE" -ne 0 ]; then
    HAS_FAILURES=1
fi

# ------------------------------------------------------------
# INSTALLER EXECUTION
# ------------------------------------------------------------

run_installer() {
    local installer_name="$1"
    local privilege_mode="$2"

    local installer="$KIOSK/installers/$installer_name"
    local key="installer:$installer_name"
    local log="$LOG_DIR/$installer_name.log"
    local exit_status=0

    if is_done "$key"; then
        skip "$installer_name (previously successful)"
        add_result "$installer_name" "SKIPPED" "Previously completed"
        return 0
    fi

    if [ ! -f "$installer" ]; then
        fail_msg "Installer not found: $installer"
        add_result "$installer_name" "FAILED" "Installer file not found"
        HAS_FAILURES=1
        return 1
    fi

    echo
    echo "============================================================"
    echo " INSTALLER: $installer_name"
    echo " PRIVILEGE: $privilege_mode"
    echo "============================================================"

    case "$privilege_mode" in

        user)
            if "$installer" 2>&1 | tee "$log"; then
                exit_status=0
            else
                exit_status=$?
            fi
            ;;

        self-sudo)
            if "$installer" 2>&1 | tee "$log"; then
                exit_status=0
            else
                exit_status=$?
            fi
            ;;

        root)
            if sudo "$installer" 2>&1 | tee "$log"; then
                exit_status=0
            else
                exit_status=$?
            fi
            ;;

        *)
            fail_msg "Unknown privilege mode: $privilege_mode"
            add_result "$installer_name" "FAILED" "Invalid privilege mode"
            HAS_FAILURES=1
            return 1
            ;;

    esac

    if [ "$exit_status" -eq 0 ]; then

        mark_done "$key"
        ok "$installer_name completed"
        add_result "$installer_name" "OK"

    else

        fail_msg "$installer_name failed (exit code $exit_status)"
        echo "Log: $log"
        echo
        echo "Last installer output:"
        tail -n 15 "$log" || true

        add_result "$installer_name" "FAILED" "Exit code $exit_status; log: $log"
        HAS_FAILURES=1

        return 1

    fi
}

if [ "$PACKAGE_FAILURE" -eq 0 ] && [ "$DESKTOP_SOURCE_ERROR" -eq 0 ]; then

    msg "Running installers in privilege order..."

    # Runs as cpcompany. Its application files must belong to cpcompany.
    run_installer "install_cuadre.sh" "user" || true

    # These installers call sudo internally for privileged operations.
    if sudo -v; then
        run_installer "install_anydesk.sh" "self-sudo" || true
        run_installer "install_printer.sh" "self-sudo" || true
    else
        fail_msg "sudo authentication failed before privileged installers"
        add_result "Privileged installers" "FAILED" "sudo authentication failed"
        HAS_FAILURES=1
    fi

    # These installers require root for their main operations.
    if sudo -v; then
        run_installer "install_firefox.sh" "root" || true
        run_installer "install_tailscale.sh" "root" || true
        run_installer "install_ytdlp.sh" "root" || true
    else
        fail_msg "sudo authentication failed before root installers"
        add_result "Root installers" "FAILED" "sudo authentication failed"
        HAS_FAILURES=1
    fi

else

    add_result "Installers" "NOT RUN" "Required packages or desktop source preflight failed"

fi

# ------------------------------------------------------------
# DEPLOY DESKTOP CONFIGURATION
# ------------------------------------------------------------

if [ "$PACKAGE_FAILURE" -eq 0 ] && [ "$DESKTOP_SOURCE_ERROR" -eq 0 ]; then

    msg "Deploying desktop configuration..."

    mkdir -p "$CONFIG" "$LOCAL_SHARE"

    for component in "${COMPONENTS[@]}"; do

        source="$(component_source "$component")"
        destination="$(component_destination "$component")"
        key="desktop:$component"

        if is_done "$key" && [ -d "$destination" ]; then
            skip "$component (previously deployed)"
            add_result "Desktop: $component" "SKIPPED" "Previously deployed"
            continue
        fi

        echo
        echo "----------------------------------------"
        echo "Deploying: $component"
        echo "From: $source"
        echo "To:   $destination"
        echo "----------------------------------------"

        if rm -rf "$destination" \
            && mkdir -p "$destination" \
            && cp -a "$source/." "$destination"; then

            mark_done "$key"
            ok "$component deployed"
            add_result "Desktop: $component" "OK"

        else

            fail_msg "$component deployment failed"
            add_result "Desktop: $component" "FAILED" "Could not replace destination configuration"
            HAS_FAILURES=1

        fi

    done

else

    add_result "Desktop configuration" "NOT RUN" "Required package/source checks failed"

fi

# ------------------------------------------------------------
# DESKTOP SCRIPT PERMISSIONS
# ------------------------------------------------------------

if [ "$PACKAGE_FAILURE" -eq 0 ] && [ "$DESKTOP_SOURCE_ERROR" -eq 0 ]; then

    msg "Setting desktop script permissions..."

    DESKTOP_SCRIPTS=(
        "$CONFIG/polybar/ntfy_listener.sh"
        "$CONFIG/polybar/bt-watch.sh"
        "$CONFIG/polybar/ytmusic/yt_launcher.sh"
        "$CONFIG/polybar/ytmusic/yt_autoplay.sh"
    )

    PERMISSION_ERROR=0

    for script in "${DESKTOP_SCRIPTS[@]}"; do
        if [ -f "$script" ] && chmod +x "$script"; then
            ok "$script"
        else
            fail_msg "Could not set executable permission: $script"
            PERMISSION_ERROR=1
        fi
    done

    if [ "$PERMISSION_ERROR" -eq 0 ]; then
        add_result "Desktop script permissions" "OK"
    else
        add_result "Desktop script permissions" "FAILED" "One or more chmod operations failed"
        HAS_FAILURES=1
    fi

fi

# ------------------------------------------------------------
# FINAL VALIDATION
# ------------------------------------------------------------

if [ "$PACKAGE_FAILURE" -eq 0 ] && [ "$DESKTOP_SOURCE_ERROR" -eq 0 ]; then

    msg "Running final deployment validation..."

    VALIDATION_ERROR=0

    FINAL_FILES=(
        "$CONFIG/openbox/autostart"
        "$CONFIG/polybar/config.ini"
        "$CONFIG/polybar/ntfy_listener.sh"
        "$CONFIG/polybar/bt-watch.sh"
        "$CONFIG/polybar/ytmusic/yt_launcher.sh"
        "$CONFIG/polybar/ytmusic/yt_autoplay.sh"
        "$CONFIG/conky/conky-left.conf"
        "$CONFIG/conky/conky-right.conf"
        "$LOCAL_SHARE/remmina"
    )

    for file in "${FINAL_FILES[@]}"; do
        if [ -e "$file" ]; then
            ok "$file"
        else
            fail_msg "Missing deployed item: $file"
            VALIDATION_ERROR=1
        fi
    done

    FINAL_EXECUTABLES=(
        "$CONFIG/polybar/ntfy_listener.sh"
        "$CONFIG/polybar/bt-watch.sh"
        "$CONFIG/polybar/ytmusic/yt_launcher.sh"
        "$CONFIG/polybar/ytmusic/yt_autoplay.sh"
    )

    for script in "${FINAL_EXECUTABLES[@]}"; do
        if [ -x "$script" ]; then
            ok "Executable: $script"
        else
            fail_msg "Not executable: $script"
            VALIDATION_ERROR=1
        fi
    done

    if [ "$VALIDATION_ERROR" -eq 0 ]; then
        mark_done "desktop-validation"
        add_result "Final desktop validation" "OK"
    else
        clear_done "desktop-validation"
        add_result "Final desktop validation" "FAILED" "One or more deployed files failed validation"
        HAS_FAILURES=1
    fi

fi

# ------------------------------------------------------------
# FINAL CHECKLIST
# ------------------------------------------------------------

echo
echo "============================================================"
echo "              CP COMPANY DEPLOYMENT CHECKLIST"
echo "============================================================"
echo

for index in "${!RESULT_LABELS[@]}"; do

    label="${RESULT_LABELS[$index]}"
    status="${RESULT_STATUSES[$index]}"
    detail="${RESULT_DETAILS[$index]}"

    case "$status" in
        OK)
            echo -e "${GREEN}[✓] $label — OK${NC}"
            ;;
        SKIPPED)
            echo -e "${YELLOW}[–] $label — SKIPPED${NC}"
            ;;
        FAILED)
            echo -e "${RED}[✗] $label — FAILED${NC}"
            ;;
        NOT\ RUN)
            echo -e "${YELLOW}[!] $label — NOT RUN${NC}"
            ;;
        *)
            echo "[$status] $label"
            ;;
    esac

    if [ -n "$detail" ]; then
        echo "    $detail"
    fi

done

echo
echo "Deployment state:"
echo "  $STATE_FILE"

echo
echo "Installer logs:"
echo "  $LOG_DIR"

echo

# ------------------------------------------------------------
# REBOOT GATE
# ------------------------------------------------------------

if [ "$HAS_FAILURES" -ne 0 ]; then

    echo -e "${RED}============================================================${NC}"
    echo -e "${RED}             DEPLOYMENT INCOMPLETE${NC}"
    echo -e "${RED}============================================================${NC}"
    echo
    echo "No reboot will be performed."
    echo
    echo "Correct the reported failures and run again:"
    echo
    echo "  cd /opt/kiosk"
    echo "  ./tools/deploy.sh"
    echo
    echo "Previously successful steps will be skipped."
    echo "Failed steps will be retried."
    echo

    exit 1

fi

echo -e "${GREEN}============================================================${NC}"
echo -e "${GREEN}              DEPLOYMENT COMPLETE${NC}"
echo -e "${GREEN}============================================================${NC}"
echo
echo "All required deployment steps passed."
echo "Requesting system reboot..."
echo

if sudo systemctl reboot; then
    ok "Reboot request accepted"
else
    fail_msg "Reboot request failed"
    echo "The deployment steps completed, but the system did not accept the reboot request."
    echo "Try manually:"
    echo "  sudo systemctl reboot"
    exit 1
fi
