import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../modelos/modelo_video.dart';
import '../../servicios/servicio_almacenamiento_video.dart';
import '../../servicios/servicio_gestor_archivos.dart';
import 'modelo_video_compartido.dart';
import 'servicio_bandeja_telegram.dart';

/// Resultado de guardar un lote de videos compartidos en una carpeta local.
@immutable
class ResultadoGuardadoCompartido {
  final bool exito;
  final bool cancelado;
  final String mensaje;
  final List<String> rutasGuardadas;
  final int fallidos;

  const ResultadoGuardadoCompartido({
    required this.exito,
    required this.mensaje,
    this.cancelado = false,
    this.rutasGuardadas = const [],
    this.fallidos = 0,
  });
}

/// Puente nativo desacoplado con Android (`com.example.reproductormp4/compartido`)
/// para recibir videos compartidos desde Telegram (`ACTION_SEND`, `ACTION_SEND_MULTIPLE`,
/// `ACTION_VIEW`), guardarlos con progreso en vivo y preparar reproducciones temporales.
class ServicioCompartidoNativo {
  ServicioCompartidoNativo._();

  static const MethodChannel _canal = MethodChannel(
    'com.example.reproductormp4/compartido',
  );

  static void Function(LoteCompartidoRecibido lote)? _alRecibirLote;
  static bool _inicializado = false;
  static String? _idOperacionActiva;
  static void Function(int bytesCopiados, int totalBytes)? _oyenteProgreso;

  /// Registra el listener nativo para llegadas en caliente (`onNewIntent`) y
  /// consulta si la app fue abierta en frío con un video compartido pendiente.
  static Future<void> inicializar({
    required void Function(LoteCompartidoRecibido lote) alRecibir,
  }) async {
    _alRecibirLote = alRecibir;
    if (!Platform.isAndroid) return;

    if (!_inicializado) {
      _inicializado = true;
      _canal.setMethodCallHandler(_manejarLlamadaNativa);
      unawaited(_limpiarTemporalesSilencioso());
    }

    try {
      final pendienteRaw = await _canal.invokeMethod<dynamic>(
        'obtenerCompartidoPendiente',
      );
      if (pendienteRaw is Map) {
        final lote = LoteCompartidoRecibido.desdeMapa(pendienteRaw);
        if (lote.videos.isNotEmpty) {
          _alRecibirLote?.call(lote);
        }
      }
    } catch (_) {}
  }

  /// Libera la referencia del callback al desmontar la pantalla principal.
  static void desvincularListener() {
    _alRecibirLote = null;
  }

  static Future<dynamic> _manejarLlamadaNativa(MethodCall call) async {
    switch (call.method) {
      case 'alRecibirCompartido':
        final args = call.arguments;
        if (args is Map) {
          final lote = LoteCompartidoRecibido.desdeMapa(args);
          if (lote.videos.isNotEmpty) {
            _alRecibirLote?.call(lote);
          }
        }
        return null;
      case 'alProgresoGuardado':
        final args = call.arguments;
        if (args is Map) {
          final id = args['idOperacion']?.toString();
          if (id != null && id == _idOperacionActiva) {
            final copiados = (args['bytesCopiados'] as num?)?.toInt() ?? 0;
            final total = (args['totalBytes'] as num?)?.toInt() ?? 0;
            _oyenteProgreso?.call(copiados, total);
          }
        }
        return null;
      default:
        return null;
    }
  }

  /// Guarda uno o varios videos compartidos directamente dentro de [directorioDestino],
  /// reportando el progreso por stream en [progresoNotifier].
  static Future<ResultadoGuardadoCompartido> guardarLoteEnCarpeta({
    required List<VideoCompartidoRecibido> videos,
    required String directorioDestino,
    required ValueNotifier<ProgresoGuardadoCompartido?> progresoNotifier,
    String? nombrePersonalizadoUnico,
  }) async {
    if (!Platform.isAndroid || videos.isEmpty) {
      return const ResultadoGuardadoCompartido(
        exito: false,
        mensaje: 'No hay videos válidos para guardar',
      );
    }

    final dirDestino = Directory(directorioDestino);
    if (!await dirDestino.exists()) {
      try {
        await dirDestino.create(recursive: true);
      } catch (_) {
        return const ResultadoGuardadoCompartido(
          exito: false,
          mensaje: 'No se pudo acceder a la carpeta destino',
        );
      }
    }

    final rutasGuardadas = <String>[];
    var fallidos = 0;
    var cancelado = false;

    for (var i = 0; i < videos.length; i++) {
      final video = videos[i];
      String nombreArchivo = video.nombre;
      if (videos.length == 1 &&
          nombrePersonalizadoUnico != null &&
          nombrePersonalizadoUnico.trim().isNotEmpty) {
        final ext = video.extensionConPunto;
        var limpio = nombrePersonalizadoUnico.trim();
        if (limpio.toLowerCase().endsWith(ext.toLowerCase())) {
          limpio = limpio.substring(0, limpio.length - ext.length).trim();
        }
        if (limpio.isNotEmpty) {
          nombreArchivo = '$limpio$ext';
        }
      }

      // Sanitizar caracteres no válidos en nombres provenientes de Telegram
      nombreArchivo = _sanitizarNombreArchivo(nombreArchivo);

      final rutaDestino = await ServicioGestorArchivos.resolverRutaDisponible(
        directorioDestino,
        nombreArchivo,
      );

      final idOp = 'op_${DateTime.now().microsecondsSinceEpoch}_$i';
      _idOperacionActiva = idOp;
      progresoNotifier.value = ProgresoGuardadoCompartido(
        indiceActual: i + 1,
        totalVideos: videos.length,
        bytesCopiados: 0,
        totalBytes: video.tamanoBytes,
        nombreActual: nombreArchivo,
      );

      _oyenteProgreso = (copiados, total) {
        progresoNotifier.value = ProgresoGuardadoCompartido(
          indiceActual: i + 1,
          totalVideos: videos.length,
          bytesCopiados: copiados,
          totalBytes: total > 0 ? total : video.tamanoBytes,
          nombreActual: nombreArchivo,
        );
      };

      try {
        final respuesta = await _canal.invokeMapMethod<String, dynamic>(
          'guardarUriEnArchivo',
          <String, Object>{
            'uri': video.uri,
            'rutaDestino': rutaDestino,
            'idOperacion': idOp,
          },
        );
        if (respuesta?['exito'] == true) {
          rutasGuardadas.add(rutaDestino);
        } else if (respuesta?['cancelado'] == true) {
          cancelado = true;
          break;
        } else {
          fallidos++;
        }
      } catch (_) {
        fallidos++;
      } finally {
        _oyenteProgreso = null;
        if (_idOperacionActiva == idOp) {
          _idOperacionActiva = null;
        }
      }
    }

    progresoNotifier.value = null;

    if (rutasGuardadas.isNotEmpty) {
      await ServicioBandejaTelegram.registrarCarpetaRecienteDestino(
        directorioDestino,
      );
      ServicioAlmacenamientoVideo.limpiarCache();
      ServicioGestorArchivos.versionArchivos.value++;
    }

    if (cancelado) {
      return ResultadoGuardadoCompartido(
        exito: rutasGuardadas.isNotEmpty,
        cancelado: true,
        mensaje: rutasGuardadas.isEmpty
            ? 'Guardado cancelado'
            : 'Cancelado (${rutasGuardadas.length} guardado antes de cancelar)',
        rutasGuardadas: rutasGuardadas,
        fallidos: fallidos,
      );
    }

    if (rutasGuardadas.isEmpty) {
      return const ResultadoGuardadoCompartido(
        exito: false,
        mensaje:
            'No se pudo guardar el video. Verifica el permiso de todos los archivos.',
        fallidos: 1,
      );
    }

    final nombreCarpeta = p.basename(directorioDestino);
    final cant = rutasGuardadas.length;
    final sustantivo = cant == 1 ? 'video' : 'videos';
    final verbo = cant == 1 ? 'guardado' : 'guardados';
    final detalleFallos = fallidos > 0 ? ' ($fallidos con error)' : '';

    return ResultadoGuardadoCompartido(
      exito: true,
      mensaje: '$cant $sustantivo $verbo en "$nombreCarpeta"$detalleFallos',
      rutasGuardadas: rutasGuardadas,
      fallidos: fallidos,
    );
  }

  /// Cancela la copia en curso (si hay alguna) y elimina el archivo parcial en disco.
  static Future<void> cancelarGuardadoActivo() async {
    final id = _idOperacionActiva;
    if (id == null || !Platform.isAndroid) return;
    try {
      await _canal.invokeMethod<bool>('cancelarGuardado', {'idOperacion': id});
    } catch (_) {}
  }

  /// Prepara un archivo temporal legible por `libmpv` para la opción "Solo reproducir"
  /// o `ACTION_VIEW` cuando el video compartido llega como `content://`.
  static Future<ModeloVideo?> prepararParaReproducir(
    VideoCompartidoRecibido video,
  ) async {
    if (!Platform.isAndroid) return null;
    try {
      String? rutaArchivo = video.rutaLocal;
      if (rutaArchivo == null || !await File(rutaArchivo).exists()) {
        rutaArchivo = await _canal.invokeMethod<String>(
          'prepararReproduccionTemporal',
          <String, Object>{
            'uri': video.uri,
            'nombre': _sanitizarNombreArchivo(video.nombre),
          },
        );
      }
      if (rutaArchivo == null || rutaArchivo.isEmpty) return null;
      final archivo = File(rutaArchivo);
      if (!await archivo.exists()) return null;
      final modelo = await ModeloVideo.desdeArchivoAsync(archivo);
      if (modelo.duracionTotalMs <= 0 && video.duracionMs > 0) {
        modelo.duracionTotalMs = video.duracionMs;
      }
      return modelo;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _limpiarTemporalesSilencioso() async {
    try {
      await _canal.invokeMethod<bool>('limpiarTemporalesCompartidos');
    } catch (_) {}
  }

  static String _sanitizarNombreArchivo(String nombre) {
    final limpio = nombre.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_').trim();
    if (limpio.isEmpty) {
      return 'video_telegram_${DateTime.now().millisecondsSinceEpoch}.mp4';
    }
    return limpio;
  }
}
