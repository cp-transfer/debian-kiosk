#!/bin/bash

notify-send "Reiniciando VPN..."

pkexec systemctl restart tailscaled
