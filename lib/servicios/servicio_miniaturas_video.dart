import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

import '../modelos/modelo_video.dart';

/// Genera miniaturas optimizadas bajo demanda y conserva el índice en RAM para
/// consultas O(1) sin jamás ejecutar `File.existsSync()` en el hilo de UI.
class ServicioMiniaturasVideo {
  static const MethodChannel _canalMetadatos = MethodChannel(
    'com.example.reproductormp4/metadatos',
  );
  // Máximo 2 decodificadores nativos simultáneos para no competir con el hilo
  // de renderizado a 120/144 Hz durante el scroll rápido.
  static const int _maximoTrabajosSimultaneos = 2;
  static int _trabajosActivos = 0;
  static final Queue<Completer<void>> _trabajosEnEspera = Queue();
  static final Map<String, Future<String?>> _solicitudes = {};
  static final Map<String, String> _cacheRutasMemoria = {};
  static Future<Directory>? _directorioCache;

  /// Inicializa el directorio de caché e indexa en RAM (asíncronamente) todas
  /// las miniaturas existentes en disco para acceso instantáneo en frame 0.
  static Future<void> inicializar() async {
    await (_directorioCache ??= _prepararDirectorioCache());
  }

  /// Consulta pura en RAM (O(1), cero syscalls de disco) para evitar bloqueos en `build()`.
  static String? obtenerMiniaturaEnMemoria(ModeloVideo video) {
    final clave = _crearClaveCache(video);
    return _cacheRutasMemoria[clave];
  }

  /// Extrae un lote de fotogramas clave (OPTION_CLOSEST_SYNC) en una sola sesión
  /// nativa de prioridad mínima (`THREAD_PRIORITY_LOWEST`) con pausa entre frames
  /// para no competir jamás con el decodificador hardware de libmpv.
  static Future<List<Uint8List>> extraerFramesLoteParaAviso(
    String rutaVideo, {
    required List<int> tiemposMs,
    int anchoMax = 220,
    int calidad = 65,
    int pausaEntreFramesMs = 120,
  }) async {
    if (rutaVideo.isEmpty || tiemposMs.isEmpty) return const <Uint8List>[];

    if (Platform.isAndroid) {
      try {
        final respuesta = await _canalMetadatos.invokeMethod<List<dynamic>>(
          'extraerFramesAviso',
          <String, Object>{
            'ruta': rutaVideo,
            'tiemposMs': tiemposMs,
            'anchoMax': anchoMax,
            'calidad': calidad,
            'pausaEntreFramesMs': pausaEntreFramesMs,
          },
        );
        if (respuesta != null && respuesta.isNotEmpty) {
          return respuesta
              .whereType<Uint8List>()
              .where((b) => b.isNotEmpty)
              .toList(growable: false);
        }
      } catch (_) {
        // Fallback silencioso a extracción individual si el canal nativo no responde
      }
    }

    final resultado = <Uint8List>[];
    for (var i = 0; i < tiemposMs.length; i++) {
      final bytes = await extraerFrameEnTiempo(
        rutaVideo,
        tiempoMs: tiemposMs[i],
        maxWidth: anchoMax,
        quality: calidad,
      );
      if (bytes != null && bytes.isNotEmpty) {
        resultado.add(bytes);
      }
      if (pausaEntreFramesMs > 0 && i + 1 < tiemposMs.length) {
        await Future<void>.delayed(Duration(milliseconds: pausaEntreFramesMs));
      }
    }
    return resultado;
  }

  /// Cancela de inmediato cualquier extracción nativa de frames en curso.
  static Future<void> cancelarExtraccionFramesAviso() async {
    if (!Platform.isAndroid) return;
    try {
      await _canalMetadatos.invokeMethod<bool>('cancelarExtraccionFramesAviso');
    } catch (_) {}
  }

  /// Extrae un fotograma ligero en RAM para un instante concreto [tiempoMs] sin
  /// escribir archivos temporales en disco ni saturar los decodificadores nativos.
  static Future<Uint8List?> extraerFrameEnTiempo(
    String rutaVideo, {
    required int tiempoMs,
    int maxWidth = 220,
    int quality = 65,
  }) async {
    await _adquirirTurno();
    try {
      final bytes = await VideoThumbnail.thumbnailData(
        video: rutaVideo,
        imageFormat: ImageFormat.JPEG,
        maxWidth: maxWidth,
        quality: quality,
        timeMs: tiempoMs,
      );
      if (bytes == null || bytes.isEmpty) return null;
      return bytes;
    } catch (_) {
      return null;
    } finally {
      _liberarTurno();
    }
  }

  static Future<String?> obtenerMiniatura(ModeloVideo video) {
    final clave = _crearClaveCache(video);
    final enMemoria = _cacheRutasMemoria[clave];
    if (enMemoria != null) {
      return Future.value(enMemoria);
    }
    return _solicitudes.putIfAbsent(
      clave,
      () => _obtenerOGenerar(video, clave),
    );
  }

  static Future<String?> _obtenerOGenerar(
    ModeloVideo video,
    String clave,
  ) async {
    final directorio = await (_directorioCache ??= _prepararDirectorioCache());
    final yaIndexada = _cacheRutasMemoria[clave];
    if (yaIndexada != null) {
      return yaIndexada;
    }

    final rutaMiniatura = p.join(directorio.path, '$clave.jpg');
    final archivoMiniatura = File(rutaMiniatura);

    if (await archivoMiniatura.exists()) {
      _cacheRutasMemoria[clave] = rutaMiniatura;
      return rutaMiniatura;
    }

    await _adquirirTurno();
    try {
      // Otra solicitud pudo completar el archivo mientras esta esperaba turno.
      if (await archivoMiniatura.exists()) {
        _cacheRutasMemoria[clave] = rutaMiniatura;
        return rutaMiniatura;
      }

      // 480px y calidad 78 mantienen nitidez HD en tarjetas/Hero con ~2x menos
      // tiempo de decodificación nativa y menor huella de memoria.
      Uint8List? bytes = await VideoThumbnail.thumbnailData(
        video: video.ruta,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 480,
        quality: 78,
        timeMs: _calcularFotogramaMs(video),
      );

      // Algunos videos cortos no tienen un fotograma en el tiempo elegido.
      bytes ??= await VideoThumbnail.thumbnailData(
        video: video.ruta,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 480,
        quality: 78,
        timeMs: 1000,
      );

      if (bytes == null || bytes.isEmpty) return null;
      await archivoMiniatura.writeAsBytes(bytes, flush: false);
      _cacheRutasMemoria[clave] = rutaMiniatura;
      return rutaMiniatura;
    } catch (_) {
      return null;
    } finally {
      _liberarTurno();
    }
  }

  static Future<Directory> _prepararDirectorioCache() async {
    final soporteApp = await getApplicationSupportDirectory();

    // Limpiar silenciosamente el directorio antiguo de baja resolución si existía
    final directorioAntiguo = Directory(
      p.join(soporteApp.path, 'cache_miniaturas_video'),
    );
    unawaited(
      directorioAntiguo.exists().then((existe) async {
        if (existe) {
          try {
            await directorioAntiguo.delete(recursive: true);
          } catch (_) {}
        }
      }),
    );

    final directorio = Directory(
      p.join(soporteApp.path, 'cache_miniaturas_video_hd'),
    );
    if (!await directorio.exists()) {
      await directorio.create(recursive: true);
    } else {
      // Pre-indexar asíncronamente las miniaturas existentes en RAM para que
      // obtenerMiniaturaEnMemoria() nunca tenga que tocar el disco en build().
      try {
        await for (final entidad in directorio.list(followLinks: false)) {
          if (entidad is File) {
            final nombre = p.basename(entidad.path);
            if (nombre.endsWith('.jpg')) {
              final clave = nombre.substring(0, nombre.length - 4);
              _cacheRutasMemoria[clave] = entidad.path;
            }
          }
        }
      } catch (_) {}
    }
    return directorio;
  }

  /// Elige un punto reproducible entre videos y estable entre reconstrucciones.
  static int _calcularFotogramaMs(ModeloVideo video) {
    final semilla = _hashEstable(video.ruta);
    if (video.duracionTotalMs > 10000) {
      final inicio = (video.duracionTotalMs * 0.12).round();
      final rango = (video.duracionTotalMs * 0.58).round();
      return inicio + (semilla % rango);
    }
    return 5000 + (semilla % 30000);
  }

  static String _crearClaveCache(ModeloVideo video) {
    final contenido =
        '${video.ruta}|${video.tamanoBytes}|'
        '${video.fechaModificacion.millisecondsSinceEpoch}';
    return _hashEstable(contenido).toRadixString(16).padLeft(8, '0');
  }

  static int _hashEstable(String valor) {
    var hash = 0x811C9DC5;
    for (final unidad in valor.codeUnits) {
      hash ^= unidad;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash;
  }

  static Future<void> _adquirirTurno() async {
    if (_trabajosActivos < _maximoTrabajosSimultaneos) {
      _trabajosActivos++;
      return;
    }

    final completer = Completer<void>();
    _trabajosEnEspera.add(completer);
    await completer.future;
  }

  static void _liberarTurno() {
    if (_trabajosEnEspera.isNotEmpty) {
      // LIFO: prioriza la zona actualmente visible tras un scroll rápido.
      _trabajosEnEspera.removeLast().complete();
      return;
    }
    _trabajosActivos--;
  }
}
