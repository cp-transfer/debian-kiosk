#!/bin/bash

SERVER="100.86.210.10"

VPNIP=$(tailscale ip -4 2>/dev/null)

if [ -z "$VPNIP" ]; then
    notify-send "VPN OFF"
    exit
fi

if ping -c1 -W1 "$SERVER" >/dev/null 2>&1; then
    notify-send "SERV OK • $VPNIP"
else
    notify-send "SERV OFF • $VPNIP"
fi
