# Linux Audio Fix - Realtek ALC257

Solucion al problema de microfono no reconocido en navegadores Linux con chip **Realtek ALC257**.

## El problema

El microfono Stereo interno funciona en apps nativas (Zoom, Discord, pavucontrol) pero **no aparece en navegadores** (Zen, Firefox, Brave). Solo se muestran "Digital Microphone" y "Monitor", ninguno de los cuales funciona.

## Causa raiz

El pin HDA 0x18 del codec Realtek ALC257 tiene el flag `NO_PRESENCE` hardcodeado por el driver del kernel. Esto hace que ALSA reporte el puerto como `not available`. Los navegadores filtran dispositivos con esa disponibilidad; las apps nativas no.

## Soluciones

| Solucion | Que hace | Navegadores lo ven |
|---|---|---|
| **Fix default source** | WirePlumber usa el source correcto | No |
| **Virtual microphone** | Crea copia virtual sin flag problematico | **Si** |

Se recomienda aplicar ambas.

## Uso rapido

```bash
# 1. Fix del default source (requiere sudo para hda-verb)
bash scripts/fix-audio-source.sh

# 2. Fuente virtual para navegadores
bash scripts/virtual-mic.sh

# 3. Reiniciar navegador, seleccionar "Virtual Stereo Microphone"
```

## Documentacion

| Archivo | Contenido |
|---|---|
| [01-problema-sintomas.md](01-problema-sintomas.md) | Entorno, sintomas, comandos de diagnostico |
| [02-analisis-root-cause.md](02-analisis-root-cause.md) | Analisis tecnico profundo (4 causas raiz) |
| [03-solucion-fix-audio-source.md](03-solucion-fix-audio-source.md) | Fix del default source en WirePlumber |
| [04-solucion-virtual-mic.md](04-solucion-virtual-mic.md) | Fuente virtual para navegadores |
| [05-adopcion-otros-navegadores.md](05-adopcion-otros-navegadores.md) | Guia por navegador y plataforma |
| [06-revertir-cambios.md](06-revertir-cambios.md) | Como deshacer todos los cambios |

## Scripts

```bash
# Fix-audio-source: limpia state file y fuerza metadata
bash scripts/fix-audio-source.sh --dry-run   # ver que haria
bash scripts/fix-audio-source.sh              # ejecutar

# Virtual-mic: crea fuente virtual con module-remap-source
bash scripts/virtual-mic.sh --dry-run        # ver que haria
bash scripts/virtual-mic.sh                   # ejecutar
bash scripts/virtual-mic.sh --remove          # deshacer
```

## Requisitos

- PipeWire 1.6+
- WirePlumber
- PulseAudio compatibility (pipewire-pulse)
- systemd (user session)
- `hda-verb` (de `alsa-tools`, solo para fix de pin HDA)

## Dispositivos compatibles

Probado con:
- **Chip:** Realtek ALC257
- **Card:** Ryzen HD Audio Controller (PCI `0000:64:00.6`)
- **Driver:** snd_hda_intel
- **Distro:** CachyOS (Arch-based)

Puede funcionar con otros chips Realtek HDA que tengan el mismo problema de `NO_PRESENCE` en el pin del microfono interno. Verificar con:

```bash
cat /proc/asound/card*/codec#* | grep -A 10 "Pin Complex" | grep "NO_PRESENCE"
```
