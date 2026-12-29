#!/bin/bash

# ============================================================
# CP COMPANY - DEBIAN 13 BOOTSTRAP
# Version: 1.0
#
# Purpose:
#   Establish the base graphical environment for CP COMPANY
#   store computers.
#
# This version installs/configures:
#   - Xorg
#   - Openbox
#   - LightDM
#   - Feh
#   - Picom
#   - Conky
#   - Polybar
#   - X11 utilities
#   - Network/audio/brightness utilities
#   - Noto fonts
#   - JetBrains Mono
#   - Font Awesome 6.5.1
#   - LightDM automatic login
#   - AccountsService Openbox session
#
# This version does NOT configure:
#   - Wallpaper
#   - Polybar
#   - Conky
#   - Picom
#   - Applications
#   - Printer
#   - Tailscale
#   - Remmina
#   - LocalSend
#
# Final action:
#   Reboot into the Openbox desktop.
# ============================================================

set -Eeuo pipefail

# ------------------------------------------------------------
# COLORS / OUTPUT
# ------------------------------------------------------------

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

msg() {
    echo
    echo "==> $1"
}

ok() {
    echo -e "${GREEN}[✓]${NC} $1"
}

warn() {
    echo -e "${YELLOW}[!]${NC} $1"
}

fail() {
    echo -e "${RED}[✗]${NC} $1"
    exit 1
}

# ------------------------------------------------------------
# STATE
# ------------------------------------------------------------

STATE_DIR="/var/lib/cpcompany"
STATE_FILE="$STATE_DIR/bootstrap.state"

mkdir -p "$STATE_DIR"

mark_done() {
    local stage="$1"

    touch "$STATE_FILE"

    # Remove an existing entry for this stage.
    sed -i "/^${stage}=done$/d" "$STATE_FILE"

    # Add the successful stage.
    echo "${stage}=done" >> "$STATE_FILE"
}

# ------------------------------------------------------------
# ROOT CHECK
# ------------------------------------------------------------

if [ "$EUID" -ne 0 ]; then
    fail "Run this script as root: sudo ./bootstrap.sh"
fi

# ------------------------------------------------------------
# OS CHECK
# ------------------------------------------------------------

msg "Checking operating system..."

if [ ! -f /etc/os-release ]; then
    fail "/etc/os-release not found"
fi

. /etc/os-release

if [ "$ID" != "debian" ]; then
    fail "This bootstrap requires Debian"
fi

if [ "${VERSION_CODENAME:-}" != "trixie" ]; then
    fail "This bootstrap requires Debian 13 (trixie)"
fi

ok "Debian 13 (trixie) verified"

mark_done "OS"

# ------------------------------------------------------------
# USER CHECK
# ------------------------------------------------------------

msg "Checking CP COMPANY user..."

if ! id cpcompany >/dev/null 2>&1; then
    fail "User cpcompany does not exist"
fi

if [ "$(getent passwd cpcompany | cut -d: -f6)" != "/home/cpcompany" ]; then
    fail "User cpcompany must have /home/cpcompany as its home directory"
fi

ok "User cpcompany found with /home/cpcompany as home"
echo "Store hostname: $(hostname)"
echo "The hostname will not be changed by bootstrap."

mark_done "USER"

# /opt/kiosk is provisioned separately before bootstrap.
# Do not create project directories under root's HOME.
# ------------------------------------------------------------
# APT UPDATE
# ------------------------------------------------------------

msg "Updating Debian package lists..."

if apt-get update; then
    ok "Package lists updated"
else
    fail "apt-get update failed"
fi

mark_done "APT_UPDATE"

# ------------------------------------------------------------
# BASE GRAPHICAL PACKAGES
# ------------------------------------------------------------

msg "Installing base graphical environment..."

apt-get install -y \
    sudo \
    xorg \
    xinit \
    openbox \
    lightdm \
    lightdm-gtk-greeter \
    feh \
    picom \
    conky-all \
    polybar \
    xdotool \
    x11-xserver-utils \
    dbus-x11 \
    network-manager \
    network-manager-gnome \
    pavucontrol \
    pulseaudio-utils \
    alsa-utils \
    brightnessctl \
    curl \
    wget \
    git \
    unzip \
    ca-certificates \
    pciutils \
    usbutils \
    procps \
    psmisc \
    extrepo

if [ $? -ne 0 ]; then
    fail "Base graphical package installation failed"
fi

ok "X11/Openbox/LightDM base installed"
ok "Feh installed"
ok "Picom installed"
ok "Conky installed"
ok "Polybar installed"
ok "X utilities installed"

mark_done "BASE_PACKAGES"

echo
echo "========================================"
echo " CONFIGURING EXTREPO"
echo "========================================"
echo

cat > /etc/extrepo/config.yaml <<'EOF'
---
url: https://extrepo-team.pages.debian.net/extrepo-data
dist: debian
version: trixie
# To enable repositories that host software with non-DFSG-free licenses,
# uncomment "contrib" and/or "non-free" in the list below.
enabled_policies:
- main
# - contrib
- non-free
EOF

echo "OK: /etc/extrepo/config.yaml configured"
grep -A3 '^enabled_policies:' /etc/extrepo/config.yaml

# ------------------------------------------------------------
# FONTS - DEBIAN PACKAGES
# ------------------------------------------------------------

msg "Installing Noto fonts..."

apt-get install -y \
    fonts-noto \
    fonts-noto-mono \
    fonts-noto-color-emoji

if [ $? -ne 0 ]; then
    fail "Noto font installation failed"
fi

ok "Noto font families installed"

msg "Installing JetBrains Mono..."

apt-get install -y fonts-jetbrains-mono

if [ $? -ne 0 ]; then
    fail "JetBrains Mono installation failed"
fi

ok "JetBrains Mono installed"

mark_done "FONTS"

# ------------------------------------------------------------
# FONT AWESOME
# ------------------------------------------------------------

FONT_AWESOME_VERSION="6.5.1"
FONT_DIR="/usr/local/share/fonts"
FONT_AWESOME_DIR="$FONT_DIR/fontawesome"

FONT_AWESOME_URL="https://github.com/FortAwesome/Font-Awesome/releases/download/${FONT_AWESOME_VERSION}/fontawesome-free-${FONT_AWESOME_VERSION}-desktop.zip"

msg "Installing Font Awesome ${FONT_AWESOME_VERSION}..."

mkdir -p "$FONT_AWESOME_DIR"

FA_TMP_DIR="$(mktemp -d)"
FA_ZIP="$FA_TMP_DIR/fontawesome.zip"

if wget -q --show-progress \
    -O "$FA_ZIP" \
    "$FONT_AWESOME_URL"; then

    ok "Font Awesome archive downloaded"
else
    rm -rf "$FA_TMP_DIR"
    fail "Font Awesome download failed"
fi

if unzip -q "$FA_ZIP" -d "$FA_TMP_DIR"; then
    ok "Font Awesome archive extracted"
else
    rm -rf "$FA_TMP_DIR"
    fail "Font Awesome extraction failed"
fi

FA_SOURCE="$FA_TMP_DIR/fontawesome-free-${FONT_AWESOME_VERSION}-desktop/otfs"

if [ ! -d "$FA_SOURCE" ]; then
    rm -rf "$FA_TMP_DIR"
    fail "Font Awesome OTF directory not found"
fi

cp -f "$FA_SOURCE"/*.otf "$FONT_AWESOME_DIR/"

if [ $? -ne 0 ]; then
    rm -rf "$FA_TMP_DIR"
    fail "Font Awesome font installation failed"
fi

rm -rf "$FA_TMP_DIR"

ok "Font Awesome ${FONT_AWESOME_VERSION} installed"

mark_done "FONT_AWESOME"

# ------------------------------------------------------------
# FONT CACHE
# ------------------------------------------------------------

msg "Refreshing font cache..."

if fc-cache -f; then
    ok "Font cache refreshed"
else
    fail "Font cache refresh failed"
fi

mark_done "FONT_CACHE"

# ------------------------------------------------------------
# FONT VERIFICATION
# ------------------------------------------------------------

msg "Verifying fonts..."

FONT_OK=true

if fc-match "Noto Sans" >/dev/null 2>&1; then
    ok "Noto Sans detected"
else
    warn "Noto Sans could not be verified"
    FONT_OK=false
fi

if fc-match "JetBrains Mono" >/dev/null 2>&1; then
    ok "JetBrains Mono detected"
else
    warn "JetBrains Mono could not be verified"
    FONT_OK=false
fi

if fc-match "Font Awesome 6 Free" >/dev/null 2>&1; then
    ok "Font Awesome detected"
else
    warn "Font Awesome could not be verified"
    FONT_OK=false
fi

if [ "$FONT_OK" = true ]; then
    mark_done "FONT_VERIFICATION"
else
    fail "Font verification failed"
fi

# ------------------------------------------------------------
# LIGHTDM
# ------------------------------------------------------------

msg "Configuring LightDM..."

if ! id cpcompany >/dev/null 2>&1; then
    fail "User cpcompany does not exist"
fi

cat > /etc/lightdm/lightdm.conf <<'EOF'
[Seat:*]
autologin-user=cpcompany
autologin-user-timeout=0
autologin-session=openbox
user-session=openbox
EOF

systemctl enable lightdm

if ! grep -q '^autologin-user=cpcompany$' /etc/lightdm/lightdm.conf; then
    fail "LightDM autologin user validation failed"
fi

if ! grep -q '^autologin-user-timeout=0$' /etc/lightdm/lightdm.conf; then
    fail "LightDM autologin timeout validation failed"
fi

if ! grep -q '^user-session=openbox$' /etc/lightdm/lightdm.conf; then
    fail "LightDM Openbox session validation failed"
fi

ok "LightDM configured"

mark_done "LIGHTDM"

# ------------------------------------------------------------
# ACCOUNTSSERVICE
# ------------------------------------------------------------

msg "Configuring cpcompany desktop session..."

ACCOUNTS_FILE="/var/lib/AccountsService/users/cpcompany"

mkdir -p /var/lib/AccountsService/users

if [ -f "$ACCOUNTS_FILE" ]; then

    if grep -q '^XSession=' "$ACCOUNTS_FILE"; then
        sed -i 's/^XSession=.*/XSession=openbox/' "$ACCOUNTS_FILE"
    else
        printf '\nXSession=openbox\n' >> "$ACCOUNTS_FILE"
    fi

else

    cat > "$ACCOUNTS_FILE" <<'EOF'
[User]
XSession=openbox
SystemAccount=false
EOF

fi

if ! grep -q '^XSession=openbox$' "$ACCOUNTS_FILE"; then
    fail "Failed to set cpcompany XSession to openbox"
fi

ok "cpcompany session set to Openbox"

mark_done "ACCOUNTSSERVICE"

# ------------------------------------------------------------
# OPENBOX
# ------------------------------------------------------------

msg "Configuring Openbox..."

if [ ! -x /usr/bin/openbox-session ]; then
    fail "openbox-session executable not found"
fi

if [ ! -f /usr/share/xsessions/openbox.desktop ]; then
    fail "Openbox desktop session not found"
fi

mkdir -p /etc/xdg/openbox

cat > /etc/xdg/openbox/autostart <<'EOF'
# CP COMPANY KIOSK
# Base Openbox startup

xsetroot -solid "#2B2B2B"
EOF

if [ ! -f /etc/xdg/openbox/autostart ]; then
    fail "Openbox autostart file was not created"
fi

ok "Openbox configured"

mark_done "OPENBOX"

# ------------------------------------------------------------
# FINAL VALIDATION
# ------------------------------------------------------------

msg "Running final bootstrap validation..."

if ! command -v Xorg >/dev/null 2>&1; then
    fail "Xorg validation failed"
fi

if ! command -v openbox-session >/dev/null 2>&1; then
    fail "Openbox validation failed"
fi

if ! systemctl is-enabled --quiet lightdm; then
    fail "LightDM is not enabled"
fi

if ! grep -q '^autologin-user=cpcompany$' \
    /etc/lightdm/lightdm.conf; then
    fail "LightDM autologin validation failed"
fi

if ! grep -q '^user-session=openbox$' \
    /etc/lightdm/lightdm.conf; then
    fail "LightDM Openbox session validation failed"
fi

if ! grep -q '^XSession=openbox$' \
    /var/lib/AccountsService/users/cpcompany; then
    fail "AccountsService Openbox session validation failed"
fi

if [ ! -f /usr/share/xsessions/openbox.desktop ]; then
    fail "Openbox desktop session validation failed"
fi

if [ ! -f /etc/xdg/openbox/autostart ]; then
    fail "Openbox autostart validation failed"
fi

ok "Xorg validated"
ok "Openbox session validated"
ok "LightDM enabled"
ok "LightDM autologin validated"
ok "AccountsService session validated"
ok "Openbox autostart validated"

mark_done "VALIDATION"

# ------------------------------------------------------------
# FINAL SUMMARY
# ------------------------------------------------------------

echo
echo "============================================================"
echo "                 BOOTSTRAP COMPLETE"
echo "============================================================"
echo

ok "Debian 13 verified"
ok "Base X11 packages installed"
ok "Xorg installed"
ok "Openbox installed"
ok "LightDM installed"
ok "Feh installed"
ok "Picom installed"
ok "Conky installed"
ok "Polybar installed"
ok "X utilities installed"
ok "Noto fonts installed"
ok "JetBrains Mono installed"
ok "Font Awesome ${FONT_AWESOME_VERSION} installed"
ok "Font cache refreshed"
ok "LightDM autologin configured"
ok "cpcompany sudo access configured"
ok "cpcompany Openbox session configured"
ok "Openbox session validated"

echo
echo "Bootstrap state:"
echo "  $STATE_FILE"

echo
echo
echo "Application installer has NOT been started."
echo
echo "Next stage:"
echo "  Configure the CP Company Openbox desktop"
echo
echo "The system will now reboot into Openbox."
echo "============================================================"
echo
# ------------------------------------------------------------
# SUDO VALIDATION
# ------------------------------------------------------------

msg "Validating sudo access..."

if ! command -v sudo >/dev/null 2>&1; then
    fail "sudo package is not installed"
fi

if ! getent group sudo >/dev/null 2>&1; then
    fail "sudo group does not exist"
fi

if ! id -nG cpcompany | tr ' ' '\n' | grep -qx sudo; then
    fail "cpcompany is not a member of the sudo group"
fi

if ! visudo -c >/dev/null; then
    fail "sudoers configuration is invalid"
fi

ok "cpcompany is a member of sudo and sudoers syntax is valid"
mark_done "SUDO"

sleep 5

# ------------------------------------------------------------
# FINAL ACTION
# ------------------------------------------------------------

systemctl reboot
