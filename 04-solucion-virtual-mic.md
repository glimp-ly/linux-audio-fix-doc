# 04 - Solucion: Virtual Stereo Microphone

## Problema que resuelve

Los navegadores no muestran el Stereo Microphone porque ALSA reporta su puerto como `not available` (debido al flag `NO_PRESENCE` en el pin HDA 0x18). Los navegadores filtran fuentes con `availability=not available`.

## Solucion: Fuente virtual con module-remap-source

Se crea una fuente virtual de PulseAudio que copia el Stereo Microphone. Esta fuente virtual **no hereda** el flag `not available` y es visible en todos los navegadores.

```
Stereo Microphone (not available) ──┐
                                    ├── remap-source ── Virtual Stereo Microphone (available)
Monitor (loopback del speaker)  ────┘
```

### Paso 1: Crear la fuente virtual (temporal)

```bash
pactl load-module module-remap-source \
  master=alsa_input.pci-0000_64_00.6.HiFi__Mic2__source \
  source_name=virtual-stereo-mic \
  source_properties=device.description="Virtual Stereo Microphone"
```

Esto retorna un ID de modulo. La fuente virtual aparece inmediatamente en `pactl list sources short`.

### Paso 2: Verificar

```bash
# Ver la fuente virtual
pactl list sources short | grep virtual

# Verificar que no tiene availability problematica
pactl list sources | grep -A 20 "Name: virtual-stereo-mic"

# Buscar en el navegador
# Zen/Firefox/Brave: Configuracion > Audio > Microfono
# Debe aparecer "Virtual Stereo Microphone"
```

### Paso 3: Hacerlo permanente

Ver `scripts/virtual-mic.sh` para el script completo con servicio systemd.

### Configuracion del servicio systemd

El servicio se ejecuta al iniciar sesion con un delay de 5 segundos para asegurar que PipeWire y WirePlumber esten listos.

```ini
[Unit]
Description=Create Virtual Stereo Microphone source
After=pipewire.service pipewire-pulse.service
Requires=pipewire-pulse.service

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'sleep 5 && pactl load-module module-remap-source \
  master=alsa_input.pci-0000_64_00.6.HiFi__Mic2__source \
  source_name=virtual-stereo-mic \
  source_properties=device.description="Virtual Stereo Microphone"'

[Install]
WantedBy=default.target
```

## Verificacion final

1. Reiniciar el navegador
2. Ir a Configuracion > Audio > Microfono
3. Debe aparecer **"Virtual Stereo Microphone"**
4. Seleccionarlo y probar con una llamada o grabacion

## Archivos creados/modificados

| Archivo | Descripcion |
|---|---|
| `~/.config/systemd/user/virtual-mic.service` | Servicio que crea la fuente virtual al login |

## Notas importantes

- La fuente virtual se destruye al cerrar la sesion, pero el servicio la recrea al iniciar
- El `sleep 5` es necesario para que PipeWire este listo
- Si el `source_name` o `master` cambian (por ejemplo despues de conectar un dispositivo USB), hay que actualizar el servicio
- Para verificar el nombre del source correcto: `pactl list sources short | grep HiFi__Mic2`
