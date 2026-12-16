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
/// Mantiene una instancia viva en reposo con aceleración por hardware y
/// búsqueda exacta por defecto (`hr-seek=yes` + `hr-seek-framedrop=yes`),
/// reduciendo el arranque de cada video de ~350 ms a <50 ms.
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

    await Future.wait<void>([
      // Aceleración directa por hardware en GPU (mediacodec en Android)
      setProp('hwdec', Platform.isAndroid ? 'mediacodec' : 'auto-safe'),
      setProp('hwdec-codecs', 'all'),

      // Búsqueda exacta en saltos absolutos con frame-drop rápido para no rebotar
      // al keyframe anterior en videos con GOP largo (10-15 s). El arrastre
      // continuo solicita explícitamente `absolute+keyframes`.
      setProp('hr-seek', 'yes'),
      setProp('hr-seek-framedrop', 'yes'),
      setProp('vd-lavc-fast', 'yes'),

      // Caché local buscable en RAM hacia adelante y atrás (16 MiB) para saltos
      // cortos ±10 s / ±30 s sin lecturas extra a disco.
      setProp('cache', 'yes'),
      setProp('demuxer-seekable-cache', 'yes'),
      setProp('demuxer-max-back-bytes', '16777216'),

      // Amplificador de audio por software hasta 200% (libmpv usa 130 por defecto)
      setProp('volume-max', '200'),

      // Detección rápida de pistas y subtítulos locales sin sobrecargar apertura
      setProp('sub-auto', 'fuzzy'),
      setProp('sub-file-paths', 'subs:Subs:subtitles:Subtitles'),
      setProp('audio-file-auto', 'fuzzy'),
      setProp('demuxer-lavf-probesize', '1048576'),
      setProp('demuxer-lavf-analyzeduration', '1.5'),

      // Estado limpio de pistas listo para abrir inmediatamente
      setProp('aid', 'auto'),
      setProp('sid', 'auto'),
      setProp('sub-visibility', 'no'),

      // Cadena persistente de ecualizador Modo Noche sincronizada al estado actual:
      // al mantener el grafo montado desde el inicio, activar/desactivar Modo Noche
      // modula la ganancia en caliente con `af-command` sin cortar ni vaciar el audio.
      setProp(
        'af',
        LogicaModoNocheAudio.construirCadenaAf(
          intensidad: ServicioPreferencias.modoNocheAudioNotifier.value
              ? 1.0
              : 0.0,
        ),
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

      await Future.wait<void>([
        reproductor.setRate(1.0),
        reproductor.setVolume(100.0),
        setProp(
          'af',
          LogicaModoNocheAudio.construirCadenaAf(
            intensidad: ServicioPreferencias.modoNocheAudioNotifier.value
                ? 1.0
                : 0.0,
          ),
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
