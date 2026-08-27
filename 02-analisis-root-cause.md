# 02 - Analisis Tecnico a Profundidad

## Arquitectura de audio en el sistema

```
┌─────────────────────────────────────────────────────┐
│                   NAVEGADORES                        │
│         (Zen, Firefox, Brave, Chromium)              │
│     getUserMedia() / PipeWire client API             │
└─────────────┬───────────────────────────────────────┘
              │
              ▼
┌─────────────────────────────────────────────────────┐
│              PipeWire (1.6.8)                        │
│     Node enumeration / Route availability            │
│     Filtra sources con availability=not available    │
└─────────────┬───────────────────────────────────────┘
              │
              ▼
┌─────────────────────────────────────────────────────┐
│           WirePlumber (Session Manager)              │
│   - Default node selection                           │
│   - Client access (unrestricted/flatpak/restricted)  │
│   - Route management                                 │
└─────────────┬───────────────────────────────────────┘
              │
              ▼
┌─────────────────────────────────────────────────────┐
│          ALSA / UCM (Use Case Manager)              │
│   - Profile: HiFi (Mic1, Mic2, Speaker)              │
│   - Port availability from HDA codec                 │
│   - Jack detection                                   │
└─────────────┬───────────────────────────────────────┘
              │
              ▼
┌─────────────────────────────────────────────────────┐
│         HDA Codec (Realtek ALC257)                   │
│   - Pin 0x18: Internal Mic (NO_PRESENCE)             │
│   - Pin 0x19: External Mic Jack                      │
│   - Codec verbs / Configuration registers            │
└─────────────────────────────────────────────────────┘
```

## Causa raiz #1: Pin HDA con NO_PRESENCE

### Que es NO_PRESENCE

En los codecs HDA, cada pin widget tiene un registro de 32 bits llamado **Pin Default Configuration**. Uno de los campos es `Misc`, que contiene el flag `NO_PRESENCE` (bit 12).

Cuando `NO_PRESENCE` esta activo:
- El codec **no genera eventos de jack detection** para ese pin
- ALSA reporta el puerto como **"not available"**
- PipeWire propagavailability=not available" a los clientes

### Pin 0x18 (Microfono interno - Stereo Mic)

```
Pin Default: 0x411111f0 (original) → 0x90a60140 (post fix)

Original:                          Post-fix:
  [N/A] Speaker at Ext Rear          [Fixed] Mic at Int N/A
  Conn = 1/8" (Jack externo)         Conn = Internal Fixed
  Misc = NO_PRESENCE                 Misc = NO_PRESENCE (hardcodeado)
  Unsolicited: disabled              Unsolicited: disabled
```

### Por que el fix con hda-verb no elimino NO_PRESENCE

Se usaron los verb `SET_CONFIG_DEFAULT_BYTES` (0x71c-0x71f) para escribir un nuevo pin default:

```bash
hda-verb /dev/snd/hwC2D0 0x18 0x71c 0x40  # byte 0
hda-verb /dev/snd/hwC2D0 0x18 0x71d 0x01  # byte 1
hda-verb /dev/snd/hwC2D0 0x18 0x71e 0xa6  # byte 2
hda-verb /dev/snd/hwC2D0 0x18 0x71f 0x90  # byte 3
```

El pin default SI cambio (de `0x411111f0` a `0x90a60140`), pero el kernel sigue reportando `Misc = NO_PRESENCE`. Esto indica que el driver `snd_hda_intel` con el codec ALC257 **hardcodea** el flag NO_PRESENCE para el pin 0x18 en su codigo de inicializacion (via `alc_fixup`), ignorando el valor del registro.

### Pin 0x19 (Microfono externo - Digital Mic)

```
Pin Default: 0x04a11040
  [Jack] Mic at Ext Right
  Unsolicited: tag=02, enabled=1    ← habilitado
```

Este pin tiene deteccion de jack habilitada, por lo que ALSA puede reportar su estado correctamente.

### Resultado: disponibilidad de puertos

```
Mic2 (Stereo):  availability group: Mic, not available   ← NO visible en browsers
Mic1 (Digital): availability unknown                      ← visible pero no funciona
```

## Causa raiz #2: WirePlumber default node override

WirePlumber tiene su propio algoritmo de seleccion de default node que consta de 3 hooks:

1. **`find-stored-default-node`** - Lee el state file (`~/.local/state/wireplumber/default-nodes`)
2. **`find-selected-default-node`** - Lee `default.configured.*` de metadata, da boost de prioridad 30000
3. **`find-best-default-node`** - Selecciona el nodo con mayor prioridad

### State file corrupto

El state file contenia un historial donde Mic1 (el que no funciona) estaba en el indice 0:

```ini
[default-nodes]
default.configured.audio.source=Mic2              ← correcto
default.configured.audio.source.0=Mic1            ← historial, causa conflicto
default.configured.audio.source.1=bluetooth_input
default.configured.audio.source.2=pro-input-0
```

La funcion `collectStored()` en `state-default-nodes.lua` recolecta todos los valores del historial y les asigna prioridad decreciente. Mic1 en el indice 0 obtenia prioridad `2000 + 20001 - 0 = 22001`, que podia competir con la prioridad del configured node.

### Metadata override

Aunque se seteaba `default.configured.audio.source` a Mic2 via `pw-metadata`, el session manager de WirePlumber reevaluaba periodicamente y podia seleccionar Mic1 por tener el mismo `priority.session = 2000` y aparecer primero en la enumeracion.

## Causa raiz #3: Flatpak sandbox (parcial)

Los navegadores Flatpak (Zen) tenian acceso restringido:

```
Zen (Flatpak):     sockets = cups;fallback-x11;pcsc;pulseaudio;wayland;
Discord (Flatpak): sockets = ... xdg-run/pipewire-0;  ← tenia acceso directo
```

Sin el socket `xdg-run/pipewire-0`, el navegador usaba solo la capa de compatibilidad PulseAudio. Sin embargo, este NO fue el problema principal ya que Firefox y Brave (nativos, no Flatpak) tampoco veian el Stereo Mic.

## Causa raiz #4: Filtro de navegadores por availability

Los navegadores usan `navigator.mediaDevices.enumerateDevices()` para listar dispositivos de audio. Implementaciones en Chromium y Firefox **filtran fuentes** que tienen `availability = not available` en sus puertos.

Aplicaciones nativas como Zoom y Discord usan PipeWire directamente o PulseAudio sin este filtro, por eso si veian el Stereo Mic.

### Flujo de enumeracion en navegadores

```
navigator.mediaDevices.enumerateDevices()
    ↓
PipeWire: Client API - enum_nodes()
    ↓
WirePlumber: evalua permisos del cliente
    ↓
PipeWire: retorna nodos visibles al cliente
    ↓
Navegador: filtra por port availability
    ↓
Resultado: solo muestra fuentes con availability=available
```

## Diferencia clave: por que Zoom/Discord si ven el microfono

| App | API de audio | Filtra por availability | Ve Stereo Mic |
|---|---|---|---|
| Zoom | PortAudio/PipeWire nativo | No | Si |
| Discord | PipeWire nativo (Flatpak con pipewire-0) | No | Si |
| pavucontrol | PulseAudio API | No | Si |
| Zen | PipeWire/PulseAudio (Flatpak sin pipewire-0) | Si | **No** |
| Firefox | PipeWire nativo | Si | **No** |
| Brave | PipeWire nativo | Si | **No** |
