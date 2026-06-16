Tu FFmpeg **no tiene `libx264`**, pero sí tiene **`libopenh264`**, que WhatsApp suele aceptar.

Prueba:

```bash
ffmpeg -i video.mkv \
-c:v libopenh264 \
-b:v 2M \
-pix_fmt yuv420p \
-c:a aac \
-b:a 128k \
-movflags +faststart \
video.mp4
```

También puedes verificar que existe:

```bash
ffmpeg -encoders | grep openh264
```

Deberías ver algo parecido a:

```text
V..... libopenh264
```

Si el video sigue sin ser aceptado por WhatsApp, instala el paquete de x264:

```bash
sudo dnf install x264 x264-libs
```

y luego revisa:

```bash
ffmpeg -encoders | grep 264
```

Si aparece `libopenh264` pero no `libx264`, la conversión anterior debería funcionar.

Si falla, pásame la salida de:

```bash
ffmpeg -encoders | grep 264
```

(la salida real, no la configuración completa) y también:

```bash
ffprobe video.mkv
```

para ver qué códecs tiene el MKV original.
