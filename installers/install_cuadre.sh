
#!/bin/bash

set -Eeuo pipefail

# ============================================================
# CP COMPANY - CUADRE APP INSTALLER
#
# Installs Cuadre App for the cpcompany user.
# Safe to rerun.
# Application updates are managed by Cuadre itself.
# ============================================================

REPO="https://github.com/cp-transfer/cuadre-app.git"
APP_DIR="/home/cpcompany/cuadre-app"
VENV="$APP_DIR/.venv"
PYTHON="$VENV/bin/python"
MARKER="$APP_DIR/.kiosk-install-complete"
TEMP_DIR="/home/cpcompany/cuadre-app.clone-tmp"

# ------------------------------------------------------------
# OUTPUT
# ------------------------------------------------------------

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

ok() {
    echo -e "${GREEN}[✓] $1${NC}"
}

warn() {
    echo -e "${YELLOW}[!] $1${NC}"
}

fail() {
    echo -e "${RED}[✗] $1${NC}" >&2
    exit 1
}

# ------------------------------------------------------------
# USER CHECK
# ------------------------------------------------------------

if [ "$(id -un)" != "cpcompany" ] || [ "$EUID" -eq 0 ]; then
    fail "This installer must run as cpcompany, never as root."
fi

# ------------------------------------------------------------
# REQUIREMENTS
# ------------------------------------------------------------

for command in git python3; do
    command -v "$command" >/dev/null 2>&1 ||
        fail "Required command not found: $command"
done

# ------------------------------------------------------------
# CLONE REPOSITORY IF NECESSARY
# ------------------------------------------------------------

if [ ! -d "$APP_DIR" ]; then

    echo "Cloning Cuadre App..."

    # Remove only a leftover temporary clone from an interrupted run.
    rm -rf "$TEMP_DIR"

    if ! git clone "$REPO" "$TEMP_DIR"; then
        rm -rf "$TEMP_DIR"
        fail "Could not clone Cuadre App."
    fi

    if [ ! -f "$TEMP_DIR/pyproject.toml" ]; then
        rm -rf "$TEMP_DIR"
        fail "Cloned repository is incomplete."
    fi

    mv "$TEMP_DIR" "$APP_DIR"
    ok "Cuadre repository cloned."

else

    if [ ! -f "$APP_DIR/pyproject.toml" ]; then
        fail "Cuadre source is incomplete. Inspect $APP_DIR before proceeding."
    fi

fi

# ------------------------------------------------------------
# VALIDATE EXISTING INSTALLATION
# ------------------------------------------------------------

validate_installation() {
    [ -x "$PYTHON" ] || return 1

    "$PYTHON" -m pip check >/dev/null 2>&1 || return 1

    "$PYTHON" -c \
        "import cuadre; from importlib.metadata import version; version('cuadre-app')" \
        >/dev/null 2>&1 || return 1

    return 0
}

if validate_installation; then

    ok "Cuadre App is already installed and working."

    if [ ! -f "$MARKER" ]; then
        touch "$MARKER"
    fi

    echo "Location: $APP_DIR"
    echo "Updates are managed by Cuadre App."
    exit 0

fi

warn "Cuadre installation is missing or invalid."
echo "Rebuilding the Python virtual environment..."

# ------------------------------------------------------------
# REBUILD VIRTUAL ENVIRONMENT
# ------------------------------------------------------------

rm -rf "$VENV"

if ! python3 -m venv "$VENV"; then
    fail "Could not create virtual environment. Check python3-venv."
fi

# ------------------------------------------------------------
# INSTALL APPLICATION
# ------------------------------------------------------------

echo "Installing Cuadre dependencies..."

if ! "$PYTHON" -m pip install --upgrade pip; then
    fail "Could not upgrade pip."
fi

if ! "$PYTHON" -m pip install "$APP_DIR"; then
    fail "Could not install Cuadre App."
fi

# ------------------------------------------------------------
# FINAL VALIDATION
# ------------------------------------------------------------

if ! validate_installation; then
    fail "Cuadre installation failed final validation."
fi

# ------------------------------------------------------------
# COMPLETION MARKER
# ------------------------------------------------------------

touch "$MARKER"

echo
echo "========================================"
echo " CUADRE APP INSTALLED SUCCESSFULLY"
echo "========================================"
echo
echo "Location: $APP_DIR"
echo "Python:   $PYTHON"
echo "Launch:   $PYTHON -m cuadre"
echo

ok "Installation validated and completion marker created."
