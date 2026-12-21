import 'dart:async';
import 'dart:io';

import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'logica_modo_noche_audio.dart';
import 'servicio_preferencias.dart';

/// Par de motor `Player` y `VideoController` listos para reproducción inmediata.
class InstanciaMotorVideo {
  final Player reproductor;
  final VideoController controlador;

  const InstanciaMotorVideo({
    required this.reproductor,
    required this.controlador,
  });
}

/// Pool precalentado (*Pre-Warmed Player Pool*) para `libmpv` / `media_kit`.
///
/// Mantiene una instancia viva en reposo con aceleración por hardware,
/// búsqueda exacta con `hr-seek=yes` + `hr-seek-framedrop=yes` respaldada por
/// caché local en RAM (`demuxer-readahead-secs=20`) y sin escaneo bloqueante de
/// carpeta, logrando apertura rápida y saltos ±10 s precisos.
class PiscinaReproductor {
  PiscinaReproductor._();

  static final PiscinaReproductor instancia = PiscinaReproductor._();

  /// Buffer balanceado (48 MiB) que mantiene caché hacia adelante y atrás en
  /// RAM para saltos ±10 s / ±30 s casi instantáneos sin disparar uso de memoria.
  static const int _tamanoBufferBytes = 48 * 1024 * 1024;

  InstanciaMotorVideo? _enReposo;
  Future<InstanciaMotorVideo>? _creacionEnCurso;

  /// Configura las propiedades de alto rendimiento y fast-seeking en `libmpv`
  /// en paralelo para minimizar latencia de arranque y saltos locales.
  static Future<void> configurarMotorOptimo(Player reproductor) async {
    final dynamic platform = reproductor.platform;
    if (platform == null) return;

    Future<void> setProp(String k, String v) async {
      try {
        await platform.setProperty(k, v);
      } catch (_) {}
    }

    final modoNocheActivo = ServicioPreferencias.modoNocheAudioNotifier.value;

    await Future.wait<void>([
      // Aceleración directa por hardware en GPU (mediacodec en Android)
      setProp('hwdec', Platform.isAndroid ? 'mediacodec' : 'auto-safe'),
      setProp('hwdec-codecs', 'all'),

      // Búsqueda exacta por defecto con frame-drop rápido para que los saltos
      // ±10 s, capítulos y soltado de barra aterricen en el segundo exacto sin
      // rebotar al keyframe anterior en videos con GOP largo. El arrastre
      // continuo solicita explícitamente `absolute+keyframes`.
      setProp('hr-seek', 'yes'),
      setProp('hr-seek-framedrop', 'yes'),
      setProp('vd-lavc-fast', 'yes'),
      setProp('vd-lavc-dr', 'yes'),

      // Caché local buscable en RAM hacia adelante (20 s) y atrás (24 MiB)
      // para saltos ±10 s / ±30 s casi instantáneos sin lecturas extra a disco.
      setProp('cache', 'yes'),
      setProp('demuxer-seekable-cache', 'yes'),
      setProp('demuxer-readahead-secs', '20'),
      setProp('demuxer-max-back-bytes', '25165824'),

      // Amplificador de audio por software hasta 200% (libmpv usa 130 por defecto)
      setProp('volume-max', '200'),

      // Sin escaneo síncrono de carpetas en libmpv (Dart carga subtítulos locales
      // en segundo plano tras abrir el primer fotograma) y sondeo ágil de cabeceras.
      setProp('sub-auto', 'no'),
      setProp('audio-file-auto', 'no'),
      setProp('demuxer-lavf-probesize', '524288'),
      setProp('demuxer-lavf-analyzeduration', '0.5'),

      // Estado limpio de pistas listo para abrir inmediatamente
      setProp('aid', 'auto'),
      setProp('sid', 'auto'),
      setProp('sub-visibility', 'no'),

      // Montar el grafo de filtros FFmpeg de Modo Noche únicamente cuando está
      // activado para evitar re-inicializar filtros de audio en cada open/seek.
      setProp(
        'af',
        modoNocheActivo
            ? LogicaModoNocheAudio.construirCadenaAf(intensidad: 1.0)
            : '',
      ),
    ]);
  }

  /// Crea y configura una nueva instancia lista para reproducir.
  static Future<InstanciaMotorVideo> _crearInstancia() async {
    final reproductor = Player(
      configuration: const PlayerConfiguration(bufferSize: _tamanoBufferBytes),
    );
    await configurarMotorOptimo(reproductor);
    final controlador = VideoController(
      reproductor,
      configuration: const VideoControllerConfiguration(
        enableHardwareAcceleration: true,
        androidAttachSurfaceAfterVideoParameters: true,
      ),
    );
    return InstanciaMotorVideo(
      reproductor: reproductor,
      controlador: controlador,
    );
  }

  /// Precalienta una instancia en segundo plano tras el primer frame de la app.
  void precalentarEnSegundoPlano() {
    if (_enReposo != null || _creacionEnCurso != null) return;
    _creacionEnCurso = _crearInstancia().then((instanciaCreada) {
      _creacionEnCurso = null;
      if (_enReposo == null) {
        _enReposo = instanciaCreada;
      } else {
        unawaited(instanciaCreada.reproductor.dispose().catchError((_) {}));
      }
      return instanciaCreada;
    }).catchError((Object _) {
      _creacionEnCurso = null;
      throw StateError('No se pudo precalentar el motor de video');
    });
    // Evitar errores no capturados si corre en entornos de prueba sin libmpv
    unawaited(_creacionEnCurso!.then<void>((_) {}, onError: (_) {}));
  }

  /// Entrega instantáneamente el motor precalentado si existe, o crea uno nuevo.
  Future<InstanciaMotorVideo> adquirir() async {
    final disponible = _enReposo;
    if (disponible != null) {
      _enReposo = null;
      return disponible;
    }

    final pendiente = _creacionEnCurso;
    if (pendiente != null) {
      _creacionEnCurso = null;
      try {
        final creada = await pendiente;
        if (identical(_enReposo, creada)) {
          _enReposo = null;
        }
        return creada;
      } catch (_) {
        // Si falló el precalentamiento, crear una instancia limpia ahora
      }
    }

    return _crearInstancia();
  }

  /// Recicla un motor al cerrar el reproductor o PiP para reutilizarlo en el
  /// siguiente video sin pagar arranque en frío. Si hubo fallback a software o
  /// ya hay un motor caliente en reposo, lo destruye limpiamente.
  Future<void> reciclarOLiberar({
    required Player reproductor,
    required VideoController controlador,
    bool huboFallbackSoftware = false,
  }) async {
    if (huboFallbackSoftware || _enReposo != null) {
      try {
        await reproductor.dispose();
      } catch (_) {}
      return;
    }

    try {
      await reproductor.stop();
      final dynamic platform = reproductor.platform;
      Future<void> setProp(String k, String v) async {
        if (platform == null) return;
        try {
          await platform.setProperty(k, v);
        } catch (_) {}
      }

      final modoNocheActivo = ServicioPreferencias.modoNocheAudioNotifier.value;
      await Future.wait<void>([
        reproductor.setRate(1.0),
        reproductor.setVolume(100.0),
        setProp(
          'af',
          modoNocheActivo
              ? LogicaModoNocheAudio.construirCadenaAf(intensidad: 1.0)
              : '',
        ),
        setProp('sub-delay', '0'),
        setProp('audio-delay', '0'),
        setProp('aid', 'auto'),
        setProp('sid', 'auto'),
        setProp('sub-visibility', 'no'),
        setProp('hr-seek', 'yes'),
      ]);

      if (_enReposo == null) {
        _enReposo = InstanciaMotorVideo(
          reproductor: reproductor,
          controlador: controlador,
        );
      } else {
        await reproductor.dispose();
      }
    } catch (_) {
      try {
        await reproductor.dispose();
      } catch (_) {}
    }
  }
}
