#!/bin/bash

set -Eeuo pipefail

echo "========================================"
echo " CP COMPANY - TAILSCALE INSTALLER"
echo "========================================"
echo

if [[ "$EUID" -ne 0 ]]; then
    exec sudo bash "$0" "$@"
fi

if dpkg-query -W -f='\${Status}' tailscale 2>/dev/null | grep -q "install ok installed"; then
    echo "Tailscale is already installed."
    tailscale version
    exit 0
fi

command -v curl >/dev/null 2>&1 || {
    echo "ERROR: curl is required."
    exit 1
}

echo "Installing Tailscale..."
curl -fsSL https://tailscale.com/install.sh | sh

echo
echo "========================================"
echo " TAILSCALE INSTALL COMPLETE"
echo "========================================"
echo
tailscale version
