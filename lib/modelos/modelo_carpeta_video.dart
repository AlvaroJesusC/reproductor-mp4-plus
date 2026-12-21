import 'modelo_video.dart';

/// Estadísticas agregadas precalculadas para pintar [TarjetaCarpeta] en O(1).
typedef EstadisticasProgresoCarpeta = ({
  int completados,
  double progreso,
  bool completa,
});

/// Representa una carpeta en el explorador de archivos.
class ModeloCarpetaVideo {
  final String ruta;
  final String nombre;
  final List<ModeloVideo> videos;
  final int cantidadVideosTotal;
  final int cantidadSubcarpetas;

  int _versionEstadisticas = -1;
  EstadisticasProgresoCarpeta? _estadisticasCache;

  ModeloCarpetaVideo({
    required this.ruta,
    required this.nombre,
    required this.videos,
    this.cantidadVideosTotal = 0,
    this.cantidadSubcarpetas = 0,
  });

  /// Calcula o devuelve desde caché en O(1) el progreso agregado de la carpeta
  /// para [versionProgreso], evitando iterar todos los videos en cada `build()`.
  EstadisticasProgresoCarpeta obtenerEstadisticasProgreso(int versionProgreso) {
    final cache = _estadisticasCache;
    if (cache != null && _versionEstadisticas == versionProgreso) {
      return cache;
    }

    final totalConDatos = videos.length;
    if (totalConDatos == 0) {
      const vacio = (completados: 0, progreso: 0.0, completa: false);
      _versionEstadisticas = versionProgreso;
      _estadisticasCache = vacio;
      return vacio;
    }

    var completados = 0;
    var sumaProgreso = 0.0;
    for (final v in videos) {
      if (v.estaCompletado) {
        completados++;
        sumaProgreso += 1.0;
      } else if (v.tieneProgreso) {
        sumaProgreso += v.porcentajeVisto;
      }
    }
    final progreso = (sumaProgreso / totalConDatos).clamp(0.0, 1.0);
    final calculado = (
      completados: completados,
      progreso: progreso,
      completa: completados == totalConDatos,
    );
    _versionEstadisticas = versionProgreso;
    _estadisticasCache = calculado;
    return calculado;
  }

  /// Cantidad de videos directos en la carpeta.
  int get cantidadVideos => videos.length;

  /// Cantidad total de videos a mostrar.
  int get totalVideosMostrar =>
      cantidadVideosTotal > 0 ? cantidadVideosTotal : videos.length;

  /// Resumen visual de elementos estilo explorador (ej. "4 📁 • 1 📄" o "14 🎬").
  String get resumenElementos {
    if (cantidadSubcarpetas > 0 && totalVideosMostrar > 0) {
      return '$cantidadSubcarpetas 📁 • $totalVideosMostrar 📄';
    } else if (cantidadSubcarpetas > 0) {
      return '$cantidadSubcarpetas 📁';
    } else if (totalVideosMostrar > 0) {
      return '$totalVideosMostrar 📄';
    }
    return '0 elementos';
  }

  /// Tamaño total acumulado en bytes.
  int get tamanoTotalBytes {
    return videos.fold<int>(0, (total, video) => total + video.tamanoBytes);
  }

  /// Tamaño legible total de la carpeta.
  String get tamanoTotalLegible {
    final bytes = tamanoTotalBytes;
    if (bytes == 0) return '0 B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

/// Resultado de explorar un directorio específico de forma jerárquica.
class ResultadoExploracionDirectorio {
  final String rutaActual;
  final String nombreActual;
  final String? rutaPadre;
  final List<ModeloCarpetaVideo> subcarpetas;
  final List<ModeloVideo> videosDirectos;

  ResultadoExploracionDirectorio({
    required this.rutaActual,
    required this.nombreActual,
    this.rutaPadre,
    required this.subcarpetas,
    required this.videosDirectos,
  });

  bool get estaVacia => subcarpetas.isEmpty && videosDirectos.isEmpty;
  int get totalElementos => subcarpetas.length + videosDirectos.length;
}
