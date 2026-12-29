#!/bin/bash

set -e

echo "========================================"
echo " CP COMPANY - ANYDESK INSTALLER"
echo "========================================"
echo

if dpkg-query -W -f='${Status}' anydesk 2>/dev/null \
    | grep -q "install ok installed"; then

    echo "AnyDesk is already installed."
    echo

    anydesk --version 2>/dev/null || true

    exit 0
fi

echo "Enabling AnyDesk repository..."

sudo extrepo enable anydesk

echo
echo "Updating package lists..."

sudo apt-get update

echo
echo "Installing AnyDesk..."

sudo apt-get install -y anydesk

echo
echo "========================================"
echo " ANYDESK INSTALL COMPLETE"
echo "========================================"
echo
