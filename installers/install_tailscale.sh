#!/bin/bash

set -e

echo "========================================"
echo " CP COMPANY - TAILSCALE INSTALLER"
echo "========================================"
echo

if dpkg-query -W -f='${Status}' tailscale 2>/dev/null \
    | grep -q "install ok installed"; then

    echo "Tailscale is already installed."
    echo

    tailscale version

    exit 0
fi

echo "Installing Tailscale..."

curl -fsSL https://tailscale.com/install.sh | sh

echo
echo "========================================"
echo " TAILSCALE INSTALL COMPLETE"
echo "========================================"
echo

tailscale version
