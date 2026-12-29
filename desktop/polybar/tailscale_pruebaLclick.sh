#!/bin/bash

# Configuración
SERVER="100.72.194.64"
PORT="22" # Cambia esto por un puerto que use tu servidor (22=SSH, 80=Web, etc.)

# 1. Verificar si tu propia VPN está encendida
VPNIP=$(tailscale ip -4 2>/dev/null)
if [ -z "$VPNIP" ]; then
    notify-send "VPN OFF"
    exit 1
fi

# Inicializar contador de métodos exitosos
PASSED_METHODS=0

# Método 1: Tailscale Ping (Despierta y prueba la ruta interna)
if tailscale ping --timeout=2s "$SERVER" >/dev/null 2>&1; then
    ((PASSED_METHODS++))
fi

# Método 2: Ping clásico (ICMP de Linux)
if ping -c1 -W1 "$SERVER" >/dev/null 2>&1; then
    ((PASSED_METHODS++))
fi

# Método 3: Netcat (Prueba si el servidor responde en un puerto específico)
if nc -z -w 1 "$SERVER" "$PORT" >/dev/null 2>&1; then
    ((PASSED_METHODS++))
fi

# Evaluación del sistema de votación (Requiere al menos 2 de 3 éxitos)
if [ "$PASSED_METHODS" -ge 2 ]; then
    notify-send "SERV OK • $SERVER" "El servidor debería ser accesible. Si no puedes conectar, el problema es otra causa externa."
else
    notify-send "SERV OFF • $SERVER" "El servidor no responde a los métodos de verificación."
fi
