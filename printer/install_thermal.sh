#!/bin/bash

set -euo pipefail

# ============================================================
# CP Company - Gainscha GA-E200I CUPS Installer
# Debian 13 / Trixie - amd64
# ============================================================

PRINTER_NAME="thermal"
PRINTER_LOCATION="CpCompany"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

PPD_SRC="$SCRIPT_DIR/thermal.ppd"
FILTER_SRC="$SCRIPT_DIR/rastertopdt"
LOGO_SRC="$SCRIPT_DIR/logo.png"

PPD_DEST="/etc/cups/ppd/thermal.ppd"
FILTER_DEST="/usr/lib/cups/filter/rastertopdt"

# ------------------------------------------------------------
# CUPS commands
# ------------------------------------------------------------

LPINFO="/usr/sbin/lpinfo"
LPADMIN="/usr/sbin/lpadmin"
LPOPTIONS="/usr/bin/lpoptions"
LPSTAT="/usr/bin/lpstat"
LP="/usr/bin/lp"

# ------------------------------------------------------------
# Required Debian packages
# ------------------------------------------------------------

REQUIRED_PACKAGES=(
    cups
    cups-client
    cups-filters
    libcupsimage2t64
    usbutils
)

# ------------------------------------------------------------
# Root check
# ------------------------------------------------------------

if [ "$EUID" -ne 0 ]; then
    echo "[-] Please run as root:"
    echo "    sudo ./install_thermal.sh"
    exit 1
fi

echo "=============================================="
echo " CP Company - Thermal Printer Installer"
echo "=============================================="
echo

# ------------------------------------------------------------
# Detect architecture
# ------------------------------------------------------------

ARCH="$(dpkg --print-architecture)"

echo "[+] System architecture: $ARCH"

if [ "$ARCH" != "amd64" ]; then
    echo "[-] ERROR: This installer currently expects amd64."
    echo "    Detected: $ARCH"
    exit 1
fi

# ------------------------------------------------------------
# Validate installer files
# ------------------------------------------------------------

echo
echo "[+] Checking installer files..."

if [ ! -f "$PPD_SRC" ]; then
    echo "[-] Error: thermal.ppd not found:"
    echo "    $PPD_SRC"
    exit 1
fi

if [ ! -f "$FILTER_SRC" ]; then
    echo "[-] Error: rastertopdt filter not found:"
    echo "    $FILTER_SRC"
    exit 1
fi

if [ ! -f "$LOGO_SRC" ]; then
    echo "[-] Error: logo.png not found:"
    echo "    $LOGO_SRC"
    exit 1
fi

echo "[+] Installer files OK."

# ------------------------------------------------------------
# Install ALL required packages
# ------------------------------------------------------------

echo
echo "[+] Updating APT package lists..."

apt-get update

echo
echo "[+] Installing required packages..."

apt-get install -y "${REQUIRED_PACKAGES[@]}"

echo
echo "[+] Required packages installed."

# ------------------------------------------------------------
# Verify critical packages
# ------------------------------------------------------------

echo
echo "[+] Verifying installed packages..."

for PACKAGE in "${REQUIRED_PACKAGES[@]}"; do
    if ! dpkg-query -W -f='${Status}' "$PACKAGE" 2>/dev/null \
        | grep -q "install ok installed"; then

        echo "[-] ERROR: Package is not installed:"
        echo "    $PACKAGE"
        exit 1
    fi

    VERSION="$(dpkg-query -W -f='${Version}' "$PACKAGE")"
    echo "    OK: $PACKAGE $VERSION"
done

# ------------------------------------------------------------
# Verify libcupsimage.so.2
# ------------------------------------------------------------

echo
echo "[+] Checking libcupsimage.so.2..."

LIBCUPSIMAGE="$(dpkg -L libcupsimage2t64 2>/dev/null \
    | grep -E '/libcupsimage\.so\.2(\.|$)' \
    | head -n 1 || true)"

if [ -z "$LIBCUPSIMAGE" ]; then
    echo "[-] ERROR: libcupsimage.so.2 was not found."
    echo
    echo "Installed files from libcupsimage2t64:"
    dpkg -L libcupsimage2t64 || true
    exit 1
fi

echo "[+] libcupsimage found:"
echo "    $LIBCUPSIMAGE"

# ------------------------------------------------------------
# Verify CUPS commands
# ------------------------------------------------------------

echo
echo "[+] Checking CUPS commands..."

for CMD in "$LPINFO" "$LPADMIN" "$LPOPTIONS" "$LPSTAT" "$LP"; do
    if [ ! -x "$CMD" ]; then
        echo "[-] ERROR: Required CUPS command not found:"
        echo "    $CMD"
        exit 1
    fi

    echo "    OK: $CMD"
done

# ------------------------------------------------------------
# Verify USB tools
# ------------------------------------------------------------

echo
echo "[+] Checking lsusb..."

if [ ! -x /usr/bin/lsusb ]; then
    echo "[-] ERROR: lsusb not found."
    exit 1
fi

echo "    OK: /usr/bin/lsusb"

# ------------------------------------------------------------
# Start CUPS
# ------------------------------------------------------------

echo
echo "[+] Starting/enabling CUPS..."

systemctl enable --now cups

if ! systemctl is-active --quiet cups; then
    echo "[-] ERROR: CUPS failed to start."
    systemctl status cups --no-pager -l || true
    exit 1
fi

echo "[+] CUPS is running."

# ------------------------------------------------------------
# Verify rastertopdt BEFORE installing it
# ------------------------------------------------------------

echo
echo "[+] Checking rastertopdt binary..."

if [ ! -x "$FILTER_SRC" ]; then
    echo "[-] ERROR: rastertopdt is not executable:"
    echo "    $FILTER_SRC"
    exit 1
fi

file "$FILTER_SRC"

echo
echo "[+] Checking rastertopdt dynamic libraries..."

LDD_OUTPUT="$(ldd "$FILTER_SRC" 2>&1 || true)"

echo "$LDD_OUTPUT"

if echo "$LDD_OUTPUT" | grep -q "libcupsimage.so.2 => not found"; then
    echo
    echo "[-] ERROR: rastertopdt still cannot find libcupsimage.so.2."
    echo
    echo "Installed libcupsimage package:"
    dpkg-query -W libcupsimage2t64 || true
    echo
    echo "Library files:"
    dpkg -L libcupsimage2t64 || true
    exit 1
fi

if echo "$LDD_OUTPUT" | grep -q "not found"; then
    echo
    echo "[-] ERROR: rastertopdt has unresolved libraries."
    echo
    echo "$LDD_OUTPUT"
    exit 1
fi

echo
echo "[+] rastertopdt dependencies are satisfied."

# ------------------------------------------------------------
# Install custom filter
# ------------------------------------------------------------

echo
echo "[+] Installing rastertopdt filter..."

install -o root -g root -m 755 \
    "$FILTER_SRC" \
    "$FILTER_DEST"

echo "[+] Filter installed:"
echo "    $FILTER_DEST"

# ------------------------------------------------------------
# Verify installed filter
# ------------------------------------------------------------

echo
echo "[+] Verifying installed rastertopdt..."

if [ ! -x "$FILTER_DEST" ]; then
    echo "[-] ERROR: Filter installation failed."
    exit 1
fi

LDD_INSTALLED="$(ldd "$FILTER_DEST" 2>&1 || true)"

echo "$LDD_INSTALLED"

if echo "$LDD_INSTALLED" | grep -q "not found"; then
    echo
    echo "[-] ERROR: Installed rastertopdt has missing libraries."
    exit 1
fi

echo
echo "[+] Installed rastertopdt dependencies are OK."

# ------------------------------------------------------------
# Install PPD
# ------------------------------------------------------------

echo
echo "[+] Installing thermal.ppd..."

install -o root -g lp -m 640 \
    "$PPD_SRC" \
    "$PPD_DEST"

echo "[+] PPD installed:"
echo "    $PPD_DEST"

# ------------------------------------------------------------
# Validate PPD filter
# ------------------------------------------------------------

echo
echo "[+] Checking PPD filter definition..."

if ! grep -qE '^\*cupsFilter:.*rastertopdt' "$PPD_DEST"; then
    echo "[-] ERROR: thermal.ppd does not reference rastertopdt."
    exit 1
fi

echo "[+] PPD correctly references rastertopdt."

# ------------------------------------------------------------
# Restart CUPS after filter installation
# ------------------------------------------------------------

echo
echo "[+] Restarting CUPS..."

systemctl restart cups

if ! systemctl is-active --quiet cups; then
    echo "[-] ERROR: CUPS failed after restart."
    systemctl status cups --no-pager -l || true
    exit 1
fi

echo "[+] CUPS restarted successfully."

# ------------------------------------------------------------
# Detect Gainscha / GA-E200I
# ------------------------------------------------------------

echo
echo "[+] Searching for GA-E200I USB printer..."
echo

echo "--- USB devices ---"

lsusb

echo "--- End USB devices ---"
echo

echo "--- CUPS devices ---"

LPINFO_OUTPUT="$("$LPINFO" -v 2>&1 || true)"
echo "$LPINFO_OUTPUT"

echo "--- End CUPS devices ---"
echo

# ------------------------------------------------------------
# Find device URI
# ------------------------------------------------------------

DEVICE_URI="$(
    echo "$LPINFO_OUTPUT" |
    grep -Ei 'Gainscha|GA-E200I|Philips|0471' |
    head -n 1 |
    sed 's/^[[:space:]]*//' |
    sed 's/^[^ ]*[[:space:]]*//'
)"

if [ -z "$DEVICE_URI" ]; then
    echo "[-] ERROR: GA-E200I was not detected by CUPS."
    echo
    echo "Linux USB detection:"
    lsusb | grep -Ei '0471:0055|GA-E200I|Gainscha' || true
    echo
    echo "No printer queue was created."
    exit 1
fi

echo "[+] Printer detected."
echo "    URI: $DEVICE_URI"

# ------------------------------------------------------------
# Remove existing thermal queue
# ------------------------------------------------------------

echo
echo "[+] Checking existing '$PRINTER_NAME' queue..."

if "$LPSTAT" -p "$PRINTER_NAME" >/dev/null 2>&1; then
    echo "[+] Existing queue found."
    echo "[+] Removing old queue..."

    "$LPADMIN" -x "$PRINTER_NAME"

    sleep 1
fi

# ------------------------------------------------------------
# Create CUPS printer
# ------------------------------------------------------------

echo
echo "[+] Creating CUPS printer queue..."
echo "    Name: $PRINTER_NAME"
echo "    URI:  $DEVICE_URI"
echo "    PPD:  $PPD_DEST"

"$LPADMIN" \
    -p "$PRINTER_NAME" \
    -E \
    -v "$DEVICE_URI" \
    -P "$PPD_DEST" \
    -L "$PRINTER_LOCATION" \
    -D "$PRINTER_NAME"

echo "[+] Printer queue created."

# ------------------------------------------------------------
# Enable printer
# ------------------------------------------------------------

echo
echo "[+] Enabling printer..."

"$LPADMIN" -p "$PRINTER_NAME" -E

# ------------------------------------------------------------
# Set default printer
# ------------------------------------------------------------

echo
echo "[+] Setting '$PRINTER_NAME' as default..."

"$LPOPTIONS" -d "$PRINTER_NAME"

# ------------------------------------------------------------
# Verify printer
# ------------------------------------------------------------

echo
echo "[+] Verifying printer..."

"$LPSTAT" -p "$PRINTER_NAME"
"$LPSTAT" -v "$PRINTER_NAME"

# ------------------------------------------------------------
# Final filter test
# ------------------------------------------------------------

echo
echo "[+] Final rastertopdt dependency test..."

FINAL_LDD="$(ldd "$FILTER_DEST" 2>&1 || true)"

if echo "$FINAL_LDD" | grep -q "not found"; then
    echo "[-] ERROR: Filter still has missing dependencies:"
    echo "$FINAL_LDD"
    exit 1
fi

echo "[+] All rastertopdt libraries resolved."

# ------------------------------------------------------------
# Set system-wide default printer
# ------------------------------------------------------------

echo
echo "[+] Setting system-wide default printer..."

"$LPADMIN" -d "$PRINTER_NAME"

if "$LPSTAT" -d | grep -qE ":\s*$PRINTER_NAME$"; then
    echo "[+] System-wide default printer: $PRINTER_NAME"
else
    echo "[-] ERROR: Failed to set system-wide default printer."
    exit 1
fi

# ------------------------------------------------------------
# Test print
# ------------------------------------------------------------

echo
echo "=============================================="
echo " Printer configured successfully"
echo "=============================================="
echo
echo "[+] Sending test print..."
echo "    $LOGO_SRC"
echo

JOB_ID="$("$LP" -d "$PRINTER_NAME" "$LOGO_SRC")"

echo "[+] Print job submitted:"
echo "    $JOB_ID"

echo
echo "[+] Waiting briefly for CUPS to process the job..."

sleep 3

echo
echo "[+] Final printer status:"
"$LPSTAT" -p "$PRINTER_NAME" -l || true

echo
echo "[+] Recent jobs:"
"$LPSTAT" -W all -o "$PRINTER_NAME" || true

echo
echo "=============================================="
echo " DONE"
echo "=============================================="
echo
echo "Printer queue  : $PRINTER_NAME"
echo "Default printer: yes"
echo "Filter         : $FILTER_DEST"
echo "PPD            : $PPD_DEST"
echo "Test file      : $LOGO_SRC"
echo
