# 01 - Problema y Sintomas

## Entorno del sistema

| Componente | Valor |
|---|---|
| **Chip de audio** | Realtek ALC257 (Vendor ID: `0x10ec0257`) |
| **Tarjeta de sonido** | Ryzen HD Audio Controller (PCI `0000:64:00.6`) |
| **Sistema de audio** | PipeWire 1.6.8 + WirePlumber |
| **Desktop** | Hyprland (Wayland) |
| **Distribucion** | CachyOS (Arch-based) |
| **Kernel** | snd_hda_intel driver |

## Sintomas reportados

### 1. Perfiles de audio excluyentes

Al cambiar entre perfiles de audio en pavucontrol, solo funcionaba uno a la vez:

| Perfil seleccionado | Salida de audio | Microfono |
|---|---|---|
| **Pro Audio** | No funciona | Funciona |
| **Play Hifi Quality Music** | Funciona | No funciona |
| **HiFi (Mic1, Mic2, Speaker)** | Funciona | Parcial |

**Expectativa:** Ambos deberian funcionar simultaneamente con el perfil HiFi correcto.

### 2. Microfono no visible en navegadores

Aplicaciones nativas (Zoom, Discord, pavucontrol) reconocian el **Stereo Microphone** sin problemas. Sin embargo, los navegadores (Zen, Firefox, Brave) **no mostraban** este microfono en la lista de dispositivos de audio.

Los navegadores solo mostraban:
- **Digital Microphone** (no funciona, no captura audio)
- **Monitor of Speaker** (loopback del altavoz, no es microfono real)

### 3. WirePlumber sobreescribe configuracion

Al intentar cambiar el source default con `pactl set-default-source`, WirePlumber lo reseteaba inmediatamente al valor anterior.

```
# Usuario ejecuta:
pactl set-default-source alsa_input...HiFi__Mic2__source

# Verificacion inmediata:
pactl get-default-source
# Resultado: alsa_input...HiFi__Mic1__source (el equivocado)
```

## Comandos de diagnostico

```bash
# Verificar chip Realtek
cat /proc/asound/card*/codec#* | grep -i "Vendor Id"

# Ver perfiles disponibles
pactl list cards | grep -A 30 "Active Profile"

# Ver sources con estado
wpctl status

# Ver todas las sources y sus propiedades
pactl list sources short
pactl list sources | grep -E "Name:|Description:|Active Port:"

# Verificar default source
pactl get-default-source

# Verificar metadata de PipeWire
pw-metadata -n default

# Ver estado de WirePlumber
wpctl status

# Verificar disponibilidad de puertos
pactl list cards | grep -E "available|availability"
```

## Dispositivos de audio detectados

### Cards (tarjetas)
| ID | Nombre | Tipo |
|---|---|---|
| 44 | GB206 High Definition Audio Controller | NVIDIA GPU (HDMI) |
| 45 | Radeon High Definition Audio Controller | AMD GPU (HDMI) |
| 46 | Ryzen HD Audio Controller | **Realtek ALC257 (audio principal)** |

### Fuentes (sources)
| ID | Nombre | Estado real |
|---|---|---|
| 51 | Monitor of Speaker | Loopback (no es microfono) |
| 52 | **Stereo Microphone** (Mic2) | **Funciona** - Analogico interno |
| 53 | Digital Microphone (Mic1) | **No funciona** - Digital ACP |

### Puertos en el card Realtek
| Puerto | Tipo | Disponibilidad | Funciona |
|---|---|---|---|
| Speaker | Speaker | unknown | Si (salida) |
| Mic2 (Stereo) | Mic | **not available** | Si (pero browsers lo ignoran) |
| Mic1 (Digital) | Mic | unknown | No |
| Headphones | Headphones | not available | N/A |
