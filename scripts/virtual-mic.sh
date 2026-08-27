#!/bin/bash
# =============================================================================
# virtual-mic.sh
# Crea una fuente virtual de PipeWire que copia el Stereo Microphone,
# haciéndolo visible en navegadores que filtran sources con availability=not available.
#
# Problema: El Stereo Microphone (Mic2) del Realtek ALC257 tiene el puerto
# marcado como "not available" por el flag NO_PRESENCE en el pin HDA 0x18.
# Los navegadores (Chrome, Firefox, Brave, Zen) filtran estas fuentes.
#
# Solucion: Usar module-remap-source de PulseAudio para crear una copia
# virtual que no tiene el flag de disponibilidad problematico.
#
# Este script:
#   1. Detecta automaticamente el source correcto (HiFi__Mic2__source)
#   2. Crea la fuente virtual con module-remap-source
#   3. Instala un servicio systemd para persistir entre reboots
#
# Requiere: pipewire, pipewire-pulse, systemd (user session)
# Uso: bash virtual-mic.sh [--dry-run] [--remove]
# =============================================================================

set -euo pipefail

# --- Configuracion ---
VIRTUAL_NAME="virtual-stereo-mic"
VIRTUAL_DESC="Virtual Stereo Microphone"
SERVICE_DIR="$HOME/.config/systemd/user"
SERVICE_NAME="virtual-mic.service"
DRY_RUN=false
REMOVE=false

# --- Colores ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC} $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; }

# --- Parse args ---
for arg in "$@"; do
    case $arg in
        --dry-run) DRY_RUN=true; warn "Modo dry-run" ;;
        --remove)  REMOVE=true ;;
        -h|--help)
            echo "Uso: $0 [--dry-run] [--remove]"
            echo ""
            echo "Opciones:"
            echo "  --dry-run   Muestra cambios sin aplicarlos"
            echo "  --remove    Elimina la fuente virtual y el servicio"
            exit 0
            ;;
    esac
done

# --- Modo remove ---
if $REMOVE; then
    info "Removiendo fuente virtual..."
    if ! $DRY_RUN; then
        # Descargar modulo si esta activo
        MODULE_ID=$(pactl list modules short 2>/dev/null | grep "module-remap-source" | head -1 | awk '{print $1}' || true)
        if [[ -n "$MODULE_ID" ]]; then
            pactl unload-module "$MODULE_ID" 2>/dev/null || true
            info "Modulo $MODULE_ID descargado"
        fi

        # Deshabilitar servicio
        systemctl --user disable "$SERVICE_NAME" 2>/dev/null || true
        rm -f "${SERVICE_DIR}/${SERVICE_NAME}"
        systemctl --user daemon-reload 2>/dev/null || true
        info "Servicio eliminado"
    else
        info "[DRY-RUN] Se eliminaria el modulo y el servicio"
    fi
    exit 0
fi

# --- Verificaciones ---
if ! command -v pactl &>/dev/null; then
    error "pactl no encontrado. Instala pipewire-pulse"
    exit 1
fi

if ! pactl info &>/dev/null; then
    error "No se puede conectar al daemon de PipeWire/PulseAudio"
    exit 1
fi

# --- Detectar source correcto ---
info "Detectando Stereo Microphone (HiFi__Mic2)..."

MASTER_SOURCE=""
for source in $(pactl list sources short | awk '{print $2}'); do
    if [[ "$source" == *"HiFi__Mic2__source"* ]]; then
        MASTER_SOURCE="$source"
        break
    fi
done

if [[ -z "$MASTER_SOURCE" ]]; then
    error "No se encontro HiFi__Mic2__source"
    error "Sources disponibles:"
    pactl list sources short | awk '{print "  " $2}'
    exit 1
fi

info "Source detectado: $MASTER_SOURCE"

# --- Verificar si ya existe ---
if pactl list sources short 2>/dev/null | grep -q "$VIRTUAL_NAME"; then
    warn "La fuente virtual '$VIRTUAL_NAME' ya existe"
    info "Sources actuales:"
    pactl list sources short | grep -E "virtual|Virtual"
    exit 0
fi

# --- Paso 1: Crear fuente virtual ---
info "Creando fuente virtual..."

if ! $DRY_RUN; then
    MODULE_ID=$(pactl load-module module-remap-source \
        master="$MASTER_SOURCE" \
        source_name="$VIRTUAL_NAME" \
        source_properties=device.description="$VIRTUAL_DESC" 2>&1)

    if [[ "$MODULE_ID" =~ ^[0-9]+$ ]]; then
        info "Fuente virtual creada (modulo ID: $MODULE_ID)"
    else
        error "Error al crear fuente virtual: $MODULE_ID"
        exit 1
    fi
else
    info "[DRY-RUN] Se ejecutaria:"
    echo "  pactl load-module module-remap-source \\"
    echo "    master=$MASTER_SOURCE \\"
    echo "    source_name=$VIRTUAL_NAME \\"
    echo "    source_properties=device.description=\"$VIRTUAL_DESC\""
fi

# --- Paso 2: Instalar servicio systemd ---
info "Instalando servicio systemd para persistencia..."

mkdir -p "$SERVICE_DIR"

if ! $DRY_RUN; then
    cat > "${SERVICE_DIR}/${SERVICE_NAME}" <<EOF
[Unit]
Description=Create Virtual Stereo Microphone source
After=pipewire.service pipewire-pulse.service
Requires=pipewire-pulse.service

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'sleep 5 && /usr/bin/pactl load-module module-remap-source master=${MASTER_SOURCE} source_name=${VIRTUAL_NAME} source_properties=device.description="${VIRTUAL_DESC}"'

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
info "Sources disponibles:"
pactl list sources short
echo ""
info "Detalles de la fuente virtual:"
pactl list sources | grep -A 15 "Name: ${VIRTUAL_NAME}" || warn "Espera un momento y verifica con: pactl list sources | grep -A 15 'Name: virtual-stereo-mic'"
echo ""
info "Siguiente paso: Reinicia tu navegador y busca '${VIRTUAL_DESC}' en la lista de microfonos"
info "Para revertir: $0 --remove"
