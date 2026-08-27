# 05 - Guia de Adopcion: Aplicar a Otros Navegadores/Apps

## Aplicaciones que ya funcionan (sin cambios)

Estas apps **si ven** el Stereo Microphone porque no filtran por port availability:

| App | Tipo | API de audio | Visible |
|---|---|---|---|
| Zoom | Nativa | PortAudio/PipeWire | Si |
| Discord | Flatpak | PipeWire nativo (con xdg-run/pipewire-0) | Si |
| pavucontrol | Nativa | PulseAudio API | Si |
| OBS | Nativa | PipeWire | Si |

## Navegadores compatibles con la fuente virtual

La fuente virtual **"Virtual Stereo Microphone"** funciona en todos los navegadores que usan `getUserMedia()`:

### Firefox / Zen (Firefox-based)

1. Abrir `about:config`
2. Buscar `media.navigator.mediasource.enabled` (verificar que este en `true`)
3. Ir a un sitio web que pida microfono (ej: https://mictest.net)
4. Cuando el navegador pida permiso, seleccionar **"Virtual Stereo Microphone"**
5. O ir a **Configuracion > Privacidad y Seguridad > Permisos > Microfono**
6. Seleccionar **"Virtual Stereo Microphone"** como predeterminado

### Chromium-based (Brave, Chrome, Edge)

1. Ir a `chrome://settings/content/microphone`
2. En el dropdown de dispositivos, buscar **"Virtual Stereo Microphone"**
3. Seleccionarlo como dispositivo predeterminado
4. O ir a `chrome://settings/content/devices` > AudioInput
5. Asignar permiso al sitio que necesite el microfono

### Para sitios web especificos

En cualquier navegador, al momento de que un sitio pida permiso de microfono:
1. Aparece un popup de seleccion de dispositivo
2. Seleccionar **"Virtual Stereo Microphone"** en vez de "Digital Microphone"
3. Recordar la seleccion para futuras sesiones

## Flatpak: Dar acceso a PipeWire (opcional)

Para que Zen (Flatpak) tenga acceso directo a PipeWire:

```bash
flatpak override --user app.zen_browser.zen --filesystem=xdg-run/pipewire-0
```

Esto permite que el navegador acceda directamente al socket de PipeWire en vez de usar solo la capa de compatibilidad PulseAudio. **No es estrictamente necesario** con la solucion de la fuente virtual, pero puede mejorar la latencia y enumeracion de dispositivos.

Para revertir:
```bash
flatpak override --user --reset app.zen_browser.zen
```

## Aplicaciones de videoconferencia web

### Google Meet
1. Abrir Meet
2. Antes de entrar a la reunion, hacer clic en los tres puntos (configuracion)
3. En Audio, seleccionar **"Virtual Stereo Microphone"**

### Microsoft Teams (web)
1. Ir a la reunion o llamada
2. Hacer clic en los tres puntos > Configuracion > Dispositivos
3. En Microfono, seleccionar **"Virtual Stereo Microphone"**

### Discord (web)
1. Configuracion de usuario > Voz y video
2. En Dispositivo de entrada, seleccionar **"Virtual Stereo Microphone"**

### Jitsi Meet
1. Antes de unirse, hacer clic en el icono de engranaje
2. Seleccionar **"Virtual Stereo Microphone"** en Mic

## Verificar que funciona

```bash
# Verificar que la fuente virtual existe
pactl list sources short | grep virtual

# Verificar que recibe audio (hablar al microfono, el nivel debe subir)
wpctl status | grep -A 5 "Sources:"

# Probar en terminal con ffmpeg (opcional)
ffmpeg -f pulse -i virtual-stereo-mic -t 5 -f wav test.wav
# (hablar durante 5 segundos, luego reproducir test.wav)
```

## Solucion completa vs Solucion parcial

| Escenario | Solucion 1 (fix-audio-source) | Solucion 2 (virtual-mic) |
|---|---|---|
| Default source correcto en PipeWire | Si | Si |
| Zoom/Discord ven Stereo Mic | Si (ya lo veian) | Si |
| Navegadores ven Stereo Mic | **No** | **Si** |
| Requiere cambio en navegador | No | Si (seleccionar "Virtual") |
| Persiste entre reboots | Si (systemd) | Si (systemd) |

**Recomendacion:** Aplicar ambas soluciones. La primera corrige el default source a nivel sistema, la segunda hace el microfono visible en navegadores.
