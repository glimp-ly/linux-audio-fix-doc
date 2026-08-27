# 03 - Solucion: Fix Default Audio Source

## Problema que resuelve

WirePlumber sobreescribe el default audio source, seleccionando el Digital Microphone (que no funciona) en lugar del Stereo Microphone (que si funciona).

## Solucion: Limpiar state forzado de WirePlumber

### Paso 1: Localizar el state file

```bash
find ~/.local/state/wireplumber ~/.state/wireplumber /var/lib/wireplumber \
  -name "default-nodes" 2>/dev/null
```

Ubicacion comun: `~/.local/state/wireplumber/default-nodes`

### Paso 2: Hacer backup y limpiar

```bash
cp ~/.local/state/wireplumber/default-nodes \
   ~/.local/state/wireplumber/default-nodes.bak
```

El state file original contiene:

```ini
[default-nodes]
default.configured.audio.source=alsa_input...HiFi__Mic2__source
default.configured.audio.source.0=alsa_input...HiFi__Mic1__source  ← PROBLEMA
default.configured.audio.source.1=bluez_input...
default.configured.audio.source.2=alsa_input...pro-input-0
```

Reemplazar con solo el source correcto:

```ini
[default-nodes]
default.configured.audio.source=alsa_input.pci-0000_64_00.6.HiFi__Mic2__source
```

### Paso 3: Forzar metadata de PipeWire

```bash
# Obtener el ID de la metadata "default"
META_ID=$(pw-metadata -n default 2>/dev/null | head -1 | grep -o '[0-9]*')

# Forzar el source correcto
pw-metadata -n default $META_ID default.audio.source \
  '{"name":"alsa_input.pci-0000_64_00.6.HiFi__Mic2__source"}' 'Spa:String:JSON'

pw-metadata -n default $META_ID default.configured.audio.source \
  '{"name":"alsa_input.pci-0000_64_00.6.HiFi__Mic2__source"}' 'Spa:String:JSON'
```

### Paso 4: Crear servicio systemd para persistencia

El session manager de WirePlumber puede resetear la metadata durante runtime. Un servicio systemd refuerza la configuracion al iniciar sesion.

Ver `scripts/fix-audio-source.sh` para el script completo.

### Verificacion

```bash
# Verificar que el default source es correcto
pactl get-default-source
# Debe mostrar: alsa_input.pci-0000_64_00.6.HiFi__Mic2__source

# Verificar que el Digital Mic ya no tiene asterisco en wpctl
wpctl status | grep -A 5 "Sources:"
# El * no debe estar en "Digital Microphone"
```

## Archivos modificados

| Archivo | Accion |
|---|---|
| `~/.local/state/wireplumber/default-nodes` | Limpiado historial de sources |
| `~/.config/systemd/user/fix-audio-source.service` | Servicio para persistir metadata |
| Metadata PipeWire (runtime) | `default.audio.source` apuntando a Mic2 |

## Limitacion

Esta solucion **no resuelve** que los navegadores no muestren el Stereo Mic. Es un fix parcial que asegura que el default source sea correcto a nivel de PipeWire, pero los navegadores siguen filtrando por port availability.
