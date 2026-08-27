# 06 - Revertir Cambios

## Revertir la fuente virtual (virtual-mic)

### Opcion 1: Usar el script
```bash
bash ~/linux-audio-fix-doc/scripts/virtual-mic.sh --remove
```

### Opcion 2: Manual
```bash
# Descargar modulo
pactl list modules short | grep remap-source | awk '{print $1}' | xargs -I{} pactl unload-module {}

# Deshabilitar servicio
systemctl --user disable virtual-mic.service
rm ~/.config/systemd/user/virtual-mic.service
systemctl --user daemon-reload
```

## Revertir fix-audio-source

### Opcion 1: Manual
```bash
# Deshabilitar servicio
systemctl --user disable fix-audio-source.service
rm ~/.config/systemd/user/fix-audio-source.service
systemctl --user daemon-reload

# Restaurar state file original
cp ~/.local/state/wireplumber/default-nodes.bak \
   ~/.local/state/wireplumber/default-nodes
```

### Opcion 2: Restaurar state file y reiniciar WirePlumber
```bash
cp ~/.local/state/wireplumber/default-nodes.bak \
   ~/.local/state/wireplumber/default-nodes
wpctl exit  # WirePlumber se reinicia automaticamente
```

## Revertir Flatpak override (si se aplico)

```bash
flatpak override --user --reset app.zen_browser.zen
```

## Revertir cambio de pin HDA (si se aplico)

El cambio de pin default con hda-verb se pierde al reiniciar el codec (reboot). No necesita revertirse manualmente. Si se quiere restaurar antes del reboot:

```bash
# Restaurar pin original (requiere sudo)
sudo hda-verb /dev/snd/hwC2D0 0x18 0x71c 0xf0
sudo hda-verb /dev/snd/hwC2D0 0x18 0x71d 0x11
sudo hda-verb /dev/snd/hwC2D0 0x18 0x71e 0x11
sudo hda-verb /dev/snd/hwC2D0 0x18 0x71f 0x41
```

## Verificacion de revertido

```bash
# Verificar que no hay fuente virtual
pactl list sources short | grep virtual
# Debe mostrar nada

# Verificar servicios deshabilitados
systemctl --user list-unit-files | grep -E "fix-audio|virtual-mic"
# Debe mostrar "disabled"

# Verificar state file
cat ~/.local/state/wireplumber/default-nodes
# Debe tener el contenido original o estar vacio
```

## Archivos afectados (resumen)

| Archivo | Al revertir |
|---|---|
| `~/.config/systemd/user/fix-audio-source.service` | Eliminar |
| `~/.config/systemd/user/virtual-mic.service` | Eliminar |
| `~/.local/state/wireplumber/default-nodes` | Restaurar de `.bak` |
| Flatpak override | `flatpak override --user --reset app.zen_browser.zen` |
