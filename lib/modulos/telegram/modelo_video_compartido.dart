import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../modelos/modelo_video.dart';

/// Video individual recibido desde Telegram u otra app mediante Android Share/View.
@immutable
class VideoCompartidoRecibido {
  final String uri;
  final String nombre;
  final int tamanoBytes;
  final int duracionMs;
  final String mimeType;
  final Uint8List? miniaturaBytes;
  final String? rutaLocal;

  const VideoCompartidoRecibido({
    required this.uri,
    required this.nombre,
    this.tamanoBytes = 0,
    this.duracionMs = 0,
    this.mimeType = '',
    this.miniaturaBytes,
    this.rutaLocal,
  });

  factory VideoCompartidoRecibido.desdeMapa(Map<Object?, Object?> mapa) {
    final miniaturaRaw = mapa['miniaturaBytes'];
    final Uint8List? miniatura = miniaturaRaw is Uint8List && miniaturaRaw.isNotEmpty
        ? miniaturaRaw
        : null;
    final tamanoRaw = mapa['tamanoBytes'];
    final duracionRaw = mapa['duracionMs'];
    return VideoCompartidoRecibido(
      uri: mapa['uri']?.toString() ?? '',
      nombre: mapa['nombre']?.toString() ?? 'video_telegram.mp4',
      tamanoBytes: tamanoRaw is num ? tamanoRaw.toInt() : 0,
      duracionMs: duracionRaw is num ? duracionRaw.toInt() : 0,
      mimeType: mapa['mimeType']?.toString() ?? '',
      miniaturaBytes: miniatura,
      rutaLocal: mapa['rutaLocal']?.toString(),
    );
  }

  /// Nombre base sin extensión para prellenar el campo de renombrado.
  String get nombreSinExtension {
    final ext = p.extension(nombre);
    if (ext.isEmpty || ext.length >= nombre.length) return nombre;
    return nombre.substring(0, nombre.length - ext.length);
  }

  /// Extensión con punto (por defecto `.mp4` si no venía especificada).
  String get extensionConPunto {
    final ext = p.extension(nombre).toLowerCase();
    return ext.isNotEmpty ? ext : '.mp4';
  }

  /// Tamaño formateado en español (KB / MB / GB).
  String get tamanoLegible {
    if (tamanoBytes <= 0) return 'Tamaño desconocido';
    if (tamanoBytes < 1024) return '$tamanoBytes B';
    if (tamanoBytes < 1024 * 1024) {
      return '${(tamanoBytes / 1024).toStringAsFixed(1)} KB';
    }
    if (tamanoBytes < 1024 * 1024 * 1024) {
      return '${(tamanoBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(tamanoBytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  /// Duración formateada (`mm:ss` o `hh:mm:ss`), o vacío si se desconoce.
  String get duracionLegible =>
      duracionMs > 0 ? ModeloVideo.formatearTiempo(duracionMs) : '';
}

/// Lote de uno o más videos recibidos por un Intent de Android.
@immutable
class LoteCompartidoRecibido {
  /// `'compartir'` para ACTION_SEND / ACTION_SEND_MULTIPLE, `'ver'` para ACTION_VIEW.
  final String accion;
  final List<VideoCompartidoRecibido> videos;
  final int timestampMs;

  const LoteCompartidoRecibido({
    required this.accion,
    required this.videos,
    required this.timestampMs,
  });

  factory LoteCompartidoRecibido.desdeMapa(Map<Object?, Object?> mapa) {
    final accion = mapa['accion']?.toString() ?? 'compartir';
    final timestampRaw = mapa['timestampMs'];
    final listaRaw = mapa['videos'];
    final videos = <VideoCompartidoRecibido>[];
    if (listaRaw is List) {
      for (final item in listaRaw) {
        if (item is Map) {
          final video = VideoCompartidoRecibido.desdeMapa(item);
          if (video.uri.isNotEmpty) {
            videos.add(video);
          }
        }
      }
    }
    return LoteCompartidoRecibido(
      accion: accion,
      videos: List.unmodifiable(videos),
      timestampMs: timestampRaw is num
          ? timestampRaw.toInt()
          : DateTime.now().millisecondsSinceEpoch,
    );
  }

  bool get esReproduccionDirecta => accion == 'ver';
  bool get esUnico => videos.length == 1;
  int get cantidad => videos.length;

  int get tamanoTotalBytes =>
      videos.fold<int>(0, (acc, v) => acc + v.tamanoBytes);

  String get tamanoTotalLegible {
    final bytes = tamanoTotalBytes;
    if (bytes <= 0) return '';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

/// Progreso en vivo durante el guardado por stream de videos compartidos.
@immutable
class ProgresoGuardadoCompartido {
  final int indiceActual;
  final int totalVideos;
  final int bytesCopiados;
  final int totalBytes;
  final String nombreActual;

  const ProgresoGuardadoCompartido({
    required this.indiceActual,
    required this.totalVideos,
    required this.bytesCopiados,
    required this.totalBytes,
    required this.nombreActual,
  });

  double get fraccionVideoActual {
    if (totalBytes <= 0) return 0.0;
    return (bytesCopiados / totalBytes).clamp(0.0, 1.0);
  }

  double get fraccionGlobal {
    if (totalVideos <= 0) return 0.0;
    final completados = (indiceActual - 1).clamp(0, totalVideos);
    return ((completados + fraccionVideoActual) / totalVideos).clamp(0.0, 1.0);
  }

  String get progresoBytesLegible {
    if (bytesCopiados <= 0 && totalBytes <= 0) return 'Preparando...';
    final copiadoMb = (bytesCopiados / (1024 * 1024)).toStringAsFixed(1);
    if (totalBytes > 0) {
      final totalMb = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
      return '$copiadoMb MB / $totalMb MB';
    }
    return '$copiadoMb MB copiados';
  }
}

/// Estado reactivo e inmutable de la Bandeja de Telegram.
@immutable
class EstadoBandejaTelegram {
  final List<ModeloVideo> videos;
  final Set<String> rutasNuevas;
  final bool estaEscaneando;

  const EstadoBandejaTelegram({
    this.videos = const [],
    this.rutasNuevas = const {},
    this.estaEscaneando = false,
  });

  static const EstadoBandejaTelegram vacio = EstadoBandejaTelegram();

  int get cantidadTotal => videos.length;
  int get cantidadNuevos => rutasNuevas.length;
  bool get tienePendientes => videos.isNotEmpty;
  bool get tieneNuevos => rutasNuevas.isNotEmpty;

  int get tamanoTotalBytes =>
      videos.fold<int>(0, (acc, v) => acc + v.tamanoBytes);

  String get tamanoTotalLegible {
    final bytes = tamanoTotalBytes;
    if (bytes <= 0) return '0 MB';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  EstadoBandejaTelegram copyWith({
    List<ModeloVideo>? videos,
    Set<String>? rutasNuevas,
    bool? estaEscaneando,
  }) {
    return EstadoBandejaTelegram(
      videos: videos ?? this.videos,
      rutasNuevas: rutasNuevas ?? this.rutasNuevas,
      estaEscaneando: estaEscaneando ?? this.estaEscaneando,
    );
  }
}
