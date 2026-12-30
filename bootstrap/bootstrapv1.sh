#!/bin/bash

# ============================================================
# CP COMPANY - DEBIAN 13 BOOTSTRAP
# Version: 1.0
#
# Purpose:
#   Establish the base graphical environment for CP COMPANY
#   store computers.
#
# Final action:
#   Reboot into an unconfigured Openbox desktop.
# ============================================================

set -u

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
# ROOT CHECK
# ------------------------------------------------------------

if [ "$EUID" -ne 0 ]; then
    fail "Run this script as root: sudo ./bootstrapv1.sh"
fi

# ------------------------------------------------------------
# STATE
# ------------------------------------------------------------

KIOSK_DIR="/opt/kiosk"
STATE_DIR="/var/lib/cpcompany"
STATE_FILE="$STATE_DIR/bootstrap.state"

mkdir -p "$STATE_DIR"

mark_done() {
    local stage="$1"

    touch "$STATE_FILE"
    sed -i "/^${stage}=done$/d" "$STATE_FILE"
    echo "${stage}=done" >> "$STATE_FILE"
}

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

ok "User cpcompany found"
mark_done "USER"

# ------------------------------------------------------------
# PROJECT DIRECTORY
# ------------------------------------------------------------

msg "Checking kiosk project directory..."

mkdir -p \
    "$KIOSK_DIR" \
    "$KIOSK_DIR/installers" \
    "$KIOSK_DIR/config" \
    "$KIOSK_DIR/scripts"

ok "Kiosk project directory ready: $KIOSK_DIR"
mark_done "DIRECTORIES"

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

if ! apt-get install -y \
    sudo \
    xorg \
    xinit \
    openbox \
    lightdm \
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
    extrepo; then

    fail "Base graphical package installation failed"
fi

ok "Base graphical packages installed"
mark_done "BASE_PACKAGES"

# ------------------------------------------------------------
# CONFIGURE EXTREPO
# ------------------------------------------------------------

msg "Configuring extrepo..."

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

if ! grep -q '^version: trixie$' /etc/extrepo/config.yaml; then
    fail "extrepo configuration validation failed"
fi

ok "extrepo configured"
mark_done "EXTREPO"

# ------------------------------------------------------------
# FONTS - DEBIAN PACKAGES
# ------------------------------------------------------------

msg "Installing Noto fonts..."

if ! apt-get install -y \
    fonts-noto \
    fonts-noto-mono \
    fonts-noto-color-emoji; then

    fail "Noto font installation failed"
fi

ok "Noto fonts installed"

msg "Installing JetBrains Mono..."

if ! apt-get install -y fonts-jetbrains-mono; then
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

if ! wget -q --show-progress -O "$FA_ZIP" "$FONT_AWESOME_URL"; then
    rm -rf "$FA_TMP_DIR"
    fail "Font Awesome download failed"
fi

if ! unzip -q "$FA_ZIP" -d "$FA_TMP_DIR"; then
    rm -rf "$FA_TMP_DIR"
    fail "Font Awesome extraction failed"
fi

FA_SOURCE="$FA_TMP_DIR/fontawesome-free-${FONT_AWESOME_VERSION}-desktop/otfs"

if [ ! -d "$FA_SOURCE" ]; then
    rm -rf "$FA_TMP_DIR"
    fail "Font Awesome OTF directory not found"
fi

if ! cp -f "$FA_SOURCE"/*.otf "$FONT_AWESOME_DIR/"; then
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

if ! fc-cache -f; then
    fail "Font cache refresh failed"
fi

ok "Font cache refreshed"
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

cat > /etc/lightdm/lightdm.conf <<'EOF'
[Seat:*]
autologin-user=cpcompany
autologin-user-timeout=0
autologin-session=openbox
user-session=openbox
EOF

if ! systemctl enable lightdm; then
    fail "Could not enable LightDM"
fi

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
# ACCOUNTSERVICE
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
# SUDO GROUP
# ------------------------------------------------------------

msg "Adding cpcompany to sudo group..."

if ! getent group sudo >/dev/null 2>&1; then
    fail "The sudo group does not exist"
fi

if ! /usr/sbin/usermod -aG sudo cpcompany; then
    fail "Failed to add cpcompany to sudo group"
fi

if ! id -nG cpcompany | grep -qw sudo; then
    fail "cpcompany sudo group validation failed"
fi

ok "cpcompany added to sudo group"
mark_done "SUDO"

# ------------------------------------------------------------
# FINAL VALIDATION
# ------------------------------------------------------------

msg "Running final bootstrap validation..."

command -v Xorg >/dev/null 2>&1 \
    || fail "Xorg validation failed"

command -v openbox-session >/dev/null 2>&1 \
    || fail "Openbox validation failed"

command -v sudo >/dev/null 2>&1 \
    || fail "sudo command not found"

systemctl is-enabled --quiet lightdm \
    || fail "LightDM is not enabled"

grep -q '^autologin-user=cpcompany$' /etc/lightdm/lightdm.conf \
    || fail "LightDM autologin validation failed"

grep -q '^user-session=openbox$' /etc/lightdm/lightdm.conf \
    || fail "LightDM Openbox session validation failed"

grep -q '^XSession=openbox$' "$ACCOUNTS_FILE" \
    || fail "AccountsService Openbox session validation failed"

[ -f /usr/share/xsessions/openbox.desktop ] \
    || fail "Openbox desktop session validation failed"

[ -f /etc/xdg/openbox/autostart ] \
    || fail "Openbox autostart validation failed"

ok "Xorg validated"
ok "Openbox session validated"
ok "LightDM enabled"
ok "LightDM autologin validated"
ok "AccountsService session validated"
ok "Openbox autostart validated"
ok "sudo installed"
ok "cpcompany sudo group membership validated"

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
ok "sudo installed"
ok "Openbox installed"
ok "LightDM installed"
ok "Fonts installed"
ok "Font cache refreshed"
ok "LightDM autologin configured"
ok "cpcompany Openbox session configured"
ok "cpcompany sudo group configured"
ok "Openbox session validated"

echo
echo "Bootstrap state:"
echo "  $STATE_FILE"

echo
echo "Kiosk project directory:"
echo "  $KIOSK_DIR"

echo
echo "Application installers have NOT been started."
echo
echo "Next stage:"
echo "  Run /opt/kiosk/tools/deploy.sh as cpcompany"
echo
echo "The system will now reboot into Openbox."
echo "============================================================"
echo

sleep 5

# ------------------------------------------------------------
# FINAL ACTION
# ------------------------------------------------------------

if systemctl reboot; then
    ok "Reboot request accepted"
else
    fail "Could not request system reboot"
fi
