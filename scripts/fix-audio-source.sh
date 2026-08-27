#!/bin/bash
# =============================================================================
# fix-audio-source.sh
# Corrige el default audio source en WirePlumber para que apunte al
# Stereo Microphone (Mic2) en lugar del Digital Microphone (Mic1).
#
# Problema: WirePlumber sobreescribe el default source seleccionado por el
# usuario, forzando el Digital Microphone que no funciona.
#
# Este script:
#   1. Limpia el state file de WirePlumber (elimina historial de sources)
#   2. Fija la metadata de PipeWire al source correcto
#   3. Instala un servicio systemd que refuerza esto al iniciar sesion
#
# Requiere: pipeWire, WirePlumber, systemd (user session)
# Uso: bash fix-audio-source.sh [--dry-run]
# =============================================================================

set -euo pipefail

# --- Configuracion ---
CORRECT_SOURCE="alsa_input.pci-0000_64_00.6.HiFi__Mic2__source"
CORRECT_SINK="alsa_output.pci-0000_64_00.6.HiFi__Speaker__sink"
STATE_DIR="$HOME/.local/state/wireplumber"
STATE_FILE="$STATE_DIR/default-nodes"
SERVICE_DIR="$HOME/.config/systemd/user"
SERVICE_NAME="fix-audio-source.service"
DRY_RUN=false

# --- Colores ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC} $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; }

# --- Parse args ---
if [[ "${1:-}" == "--dry-run" ]]; then
    DRY_RUN=true
    warn "Modo dry-run: no se haran cambios"
fi

# --- Verificaciones ---
if ! command -v pw-metadata &>/dev/null; then
    error "pw-metadata no encontrado. Instala pipewire"
    exit 1
fi

if ! command -v wpctl &>/dev/null; then
    error "wpctl no encontrado. Instala wireplumber"
    exit 1
fi

if [[ ! -d "$STATE_DIR" ]]; then
    error "Directorio de WirePlumber no encontrado: $STATE_DIR"
    exit 1
fi

# --- Paso 1: Backup y limpieza del state file ---
if [[ -f "$STATE_FILE" ]]; then
    info "State file encontrado: $STATE_FILE"
    cp "$STATE_FILE" "${STATE_FILE}.bak"
    info "Backup creado: ${STATE_FILE}.bak"

    if ! $DRY_RUN; then
        cat > "$STATE_FILE" <<EOF
[default-nodes]
default.configured.audio.sink=${CORRECT_SINK}
default.configured.audio.source=${CORRECT_SOURCE}
EOF
        info "State file limpiado"
    else
        info "[DRY-RUN] Se escribiria:"
        echo "  default.configured.audio.sink=${CORRECT_SINK}"
        echo "  default.configured.audio.source=${CORRECT_SOURCE}"
    fi
else
    warn "State file no encontrado en $STATE_FILE"
fi

# --- Paso 2: Forzar metadata de PipeWire ---
info "Forzando metadata de PipeWire..."

if ! $DRY_RUN; then
    META_ID=$(pw-metadata -n default 2>/dev/null | head -1 | grep -o '[0-9]*' || echo "0")

    pw-metadata -n default "$META_ID" default.audio.source \
        "{\"name\":\"${CORRECT_SOURCE}\"}" 'Spa:String:JSON' 2>/dev/null || true

    pw-metadata -n default "$META_ID" default.configured.audio.source \
        "{\"name\":\"${CORRECT_SOURCE}\"}" 'Spa:String:JSON' 2>/dev/null || true

    pw-metadata -n default "$META_ID" default.configured.audio.sink \
        "{\"name\":\"${CORRECT_SINK}\"}" 'Spa:String:JSON' 2>/dev/null || true

    info "Metadata forzada correctamente"
else
    info "[DRY-RUN] Se forzaria la metadata via pw-metadata"
fi

# --- Paso 3: Instalar servicio systemd ---
info "Instalando servicio systemd..."

mkdir -p "$SERVICE_DIR"

if ! $DRY_RUN; then
    cat > "${SERVICE_DIR}/${SERVICE_NAME}" <<EOF
[Unit]
Description=Fix default audio source to Stereo Microphone
After=pipewire.service wireplumber.service
Requires=wireplumber.service

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'sleep 3 && /usr/bin/pw-metadata -n default 39 default.audio.source "{\\"name\\":\\"${CORRECT_SOURCE}\\"}" "Spa:String:JSON" && /usr/bin/pw-metadata -n default 39 default.configured.audio.source "{\\"name\\":\\"${CORRECT_SOURCE}\\"}" "Spa:String:JSON" && /usr/bin/pw-metadata -n default 39 default.configured.audio.sink "{\\"name\\":\\"${CORRECT_SINK}\\"}" "Spa:String:JSON"'
RemainAfterExit=no

[Install]
WantedBy=default.target
EOF

    systemctl --user daemon-reload
    systemctl --user enable "$SERVICE_NAME"
    info "Servicio habilitado: $SERVICE_NAME"
else
    info "[DRY-RUN] Se crearia el servicio en ${SERVICE_DIR}/${SERVICE_NAME}"
fi

# --- Verificacion ---
echo ""
info "=== Verificacion ==="
info "Default source actual:"
pactl get-default-source
echo ""
info "Estado de sources:"
wpctl status | grep -A 5 "Sources:"
echo ""
info "Para revertir: systemctl --user disable ${SERVICE_NAME}"
info "Backup del state file: ${STATE_FILE}.bak"
