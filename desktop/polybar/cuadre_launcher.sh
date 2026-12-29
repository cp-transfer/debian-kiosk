#!/bin/bash

APP="/home/cpcompany/cuadre-app/.venv/bin/python"

if [[ -x "$APP" ]]; then
    exec "$APP" -m cuadre
else
    notify-send "Cuadre App" "La aplicación no está instalada."
    exit 1
fi
