#!/bin/bash

SERVER="100.86.210.10"

if ! tailscale ip -4 >/dev/null 2>&1; then
    echo " VPN Off"
    exit
fi

if ping -c1 -W1 "$SERVER" >/dev/null 2>&1; then
    echo " TailStat"
else
    echo " TailStat"
fi
