
#!/bin/bash

set -euo pipefail

REPO="https://github.com/cp-transfer/cuadre-app.git"
APP_DIR="/home/cpcompany/cuadre-app"
MARKER="$APP_DIR/.kiosk-install-complete"

echo
echo "========================================"
echo " CP COMPANY - CUADRE APP INSTALLER"
echo "========================================"
echo
if [[ "$EUID" -eq 0 || "$(id -un)" != "cpcompany" ]]; then
    echo "ERROR: Run this installer as cpcompany, never as root."
    exit 1
fi


# --------------------------------------------------
# CHECK EXISTING INSTALLATION
# --------------------------------------------------

if [[ -f "$MARKER" ]]; then
    echo "Cuadre App is already installed."
    echo "Location: $APP_DIR"
    echo "Updates are managed by Cuadre App itself."
    exit 0
fi

if [[ -e "$APP_DIR" ]]; then
    echo "ERROR: Cuadre App directory exists but installation"
    echo "       is not marked as complete:"
    echo "       $APP_DIR"
    echo
    echo "No changes were made."
    exit 1
fi

# --------------------------------------------------
# CLONE REPOSITORY
# --------------------------------------------------

echo "Cloning Cuadre App..."
git clone "$REPO" "$APP_DIR"

# --------------------------------------------------
# CREATE VIRTUAL ENVIRONMENT
# --------------------------------------------------

echo
echo "Creating Python virtual environment..."
python3 -m venv "$APP_DIR/.venv"

# --------------------------------------------------
# INSTALL APPLICATION
# --------------------------------------------------

echo
echo "Installing Cuadre App..."

"$APP_DIR/.venv/bin/python" -m pip install --upgrade pip
"$APP_DIR/.venv/bin/python" -m pip install "$APP_DIR"

# --------------------------------------------------
# VALIDATE INSTALLATION
# --------------------------------------------------

echo
echo "Validating installation..."

"$APP_DIR/.venv/bin/python" -c \
    "import cuadre; from importlib.metadata import version; print('Cuadre App', version('cuadre-app'))"

# --------------------------------------------------
# MARK INSTALLATION COMPLETE
# --------------------------------------------------

touch "$MARKER"

echo
echo "========================================"
echo " CUADRE APP INSTALLED"
echo "========================================"
echo
echo "Location: $APP_DIR"
echo "Launch:   $APP_DIR/.venv/bin/python -m cuadre"
echo
