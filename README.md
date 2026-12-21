# Reproductor MP4

Reproductor de video local para Android desarrollado con Flutter y `media_kit` (`libmpv`), enfocado en fluidez en pantallas de alta tasa de refresco (hasta 144 Hz), controles intuitivos y una interfaz oscura limpia.

## Características principales

- **Reproducción y rendimiento:** motor `libmpv` con aceleración por hardware (`mediacodec`), instancia precalentada para apertura rápida y soporte para pantallas de 90/120/144 Hz.
- **Gestos en pantalla:**
  - Doble toque a los lados para retroceder o adelantar 10 segundos exactos (con acumulación en ráfaga).
  - Deslizar verticalmente para ajustar brillo (incluye atenuación nocturna) y volumen (con amplificador por software hasta 200%).
  - Deslizar horizontalmente para buscar en la línea de tiempo y mantener pulsado para velocidad temporal 2x.
  - Pellizco para zoom y paneo libre sobre el video.
- **Picture-in-Picture (PiP):** soporte para ventana flotante nativa de Android y mini-reproductor acoplado dentro de la app.
- **Audio, subtítulos y capítulos:** selección de pistas de audio y subtítulos incrustados o externos (`.srt`, `.vtt`, `.ass`), sincronización de retardo, estilizado de subtítulos, Modo Noche de audio y navegación por capítulos (con botón para saltar intro/créditos).
- **Biblioteca y gestor de archivos:** vista por carpetas, todos los videos, favoritos e historial con reanudación automática, además de organización local (crear y renombrar carpetas, renombrar videos, selección múltiple, cortar, copiar y pegar).
- **Personalización:** paleta de colores de acento, controles estándar o minimalistas, fondo difuminado (modo ambiente) y paneles con efecto glassmorphism ajustable.
- **Actualizaciones desde GitHub:** verificación y descarga directa de nuevas versiones (APK por arquitectura) desde GitHub Releases.

## Requisitos

- Flutter SDK (`^3.10.8`)
- Android Studio / Android SDK configurado
- Dispositivo físico o emulador Android

## Instalación y uso local

```bash
git clone https://github.com/AlvaroJesusC/reproductor-mp4-plus.git
cd reproductor-mp4-plus
flutter pub get
flutter run
```

## Compilación y pruebas

```bash
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```

## Estructura del proyecto

```text
lib/
├── main.dart           # Arranque de la app, 144 Hz y precalentamiento del motor
├── constantes/         # Paletas de color y temas
├── modelos/            # Modelos de video, carpetas, capítulos, pistas y ajustes
├── modulos/pip/        # Picture-in-Picture nativo y mini-reproductor in-app
├── pantallas/          # Biblioteca principal, pestañas y pantalla del reproductor
├── servicios/          # Motor libmpv, almacenamiento, preferencias, miniaturas y OTA
└── widgets/            # Tarjetas, modales y controles del reproductor
```
