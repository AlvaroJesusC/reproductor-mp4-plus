import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../../modelos/modelo_video.dart';
import '../../servicios/servicio_almacenamiento_video.dart';
import '../../servicios/servicio_gestor_archivos.dart';
import '../../servicios/servicio_preferencias.dart';
import 'modelo_video_compartido.dart';

/// Servicio aislado y reactivo para gestionar la Bandeja de Telegram:
/// - Detecta automáticamente videos descargados/guardados desde Telegram.
/// - Mantiene el conteo de videos "nuevos" (no vistos) para iluminar el botón superior.
/// - Persiste las carpetas destino recientes para organizar con 1 toque.
/// - Mueve (O(1) rename sin duplicados) o elimina videos actualizando MediaStore.
class ServicioBandejaTelegram {
  ServicioBandejaTelegram._();

  static const String _prefRutasVistas = 'telegram_bandeja_rutas_vistas_v1';
  static const String _prefCarpetasRecientes =
      'telegram_carpetas_destino_recientes_v1';
  static const int _maxCarpetasRecientes = 6;

  static const MethodChannel _canalMetadatos = MethodChannel(
    'com.example.reproductormp4/metadatos',
  );

  /// Carpetas estándar donde Telegram en Android guarda videos descargados o en galería.
  static const List<String> carpetasTelegramAndroid = [
    '/storage/emulated/0/Movies/Telegram',
    '/storage/emulated/0/Download/Telegram',
    '/storage/emulated/0/Downloads/Telegram',
    '/storage/emulated/0/Pictures/Telegram',
    '/storage/emulated/0/DCIM/Telegram',
    '/storage/emulated/0/Telegram/Telegram Video',
    '/storage/emulated/0/Telegram/Telegram Documents',
    '/storage/emulated/0/Android/media/org.telegram.messenger/Telegram/Telegram Video',
  ];

  /// Estado reactivo escuchado únicamente por el botón superior y la pantalla de bandeja.
  static final ValueNotifier<EstadoBandejaTelegram> estadoNotifier =
      ValueNotifier<EstadoBandejaTelegram>(EstadoBandejaTelegram.vacio);

  static bool _escaneoEnCurso = false;

  /// Determina si una ruta pertenece a alguna carpeta de descargas de Telegram.
  static bool esRutaDeTelegram(String ruta) {
    final norm = ruta.replaceAll('\\', '/').toLowerCase();
    return norm.contains('/telegram/') ||
        norm.endsWith('/telegram') ||
        norm.contains('/telegram video/') ||
        norm.endsWith('/telegram video');
  }

  /// Devuelve una etiqueta legible y corta del origen de Telegram (ej. `Movies / Telegram`).
  static String etiquetaOrigenTelegram(String rutaArchivo) {
    final directorio = p.dirname(rutaArchivo).replaceAll('\\', '/');
    const prefijo = '/storage/emulated/0/';
    final relativa = directorio.startsWith(prefijo)
        ? directorio.substring(prefijo.length)
        : directorio;
    final segmentos = relativa
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
    if (segmentos.length >= 2) {
      return '${segmentos[segmentos.length - 2]} / ${segmentos.last}';
    }
    return segmentos.isNotEmpty ? segmentos.last : 'Telegram';
  }

  /// Escanea en un `Isolate` secundario las carpetas de Telegram y las fusiona
  /// opcionalmente con los videos ya enriquecidos de la biblioteca principal.
  static Future<EstadoBandejaTelegram> escanearBandeja({
    List<ModeloVideo>? videosBiblioteca,
    bool silencioso = true,
  }) async {
    if (_escaneoEnCurso) return estadoNotifier.value;
    _escaneoEnCurso = true;

    if (!silencioso) {
      estadoNotifier.value = estadoNotifier.value.copyWith(
        estaEscaneando: true,
      );
    }

    try {
      final halladosDisco = await Isolate.run(_escanearCarpetasTelegramSync);
      final mapa = <String, ModeloVideo>{};

      // Primero incorporar los de biblioteca (ya tienen duraciones/progreso/favorito)
      if (videosBiblioteca != null) {
        for (final v in videosBiblioteca) {
          if (esRutaDeTelegram(v.ruta)) {
            mapa[v.ruta] = v;
          }
        }
      }

      // Fusionar los descubiertos directamente en disco (incluye archivos recién bajados)
      final nuevosSinEnriquecer = <ModeloVideo>[];
      for (final vDisco in halladosDisco) {
        if (!mapa.containsKey(vDisco.ruta)) {
          mapa[vDisco.ruta] = vDisco;
          nuevosSinEnriquecer.add(vDisco);
        }
      }

      if (nuevosSinEnriquecer.isNotEmpty) {
        await ServicioPreferencias.enriquecerVideosConProgreso(
          nuevosSinEnriquecer,
        );
        final favoritos = await ServicioPreferencias.obtenerFavoritos();
        for (final v in nuevosSinEnriquecer) {
          v.esFavorito = favoritos.contains(v.ruta);
        }
      }

      // Ordenar del más reciente al más antiguo
      final listaOrdenada = mapa.values.toList()
        ..sort((a, b) => b.fechaModificacion.compareTo(a.fechaModificacion));

      final rutasVistas = await _leerRutasVistas();
      final rutasActuales = listaOrdenada.map((v) => v.ruta).toSet();

      // Depurar rutas vistas que ya fueron movidas o eliminadas
      final rutasVistasVigentes = rutasVistas.intersection(rutasActuales);
      if (rutasVistasVigentes.length != rutasVistas.length) {
        await _guardarRutasVistas(rutasVistasVigentes);
      }

      final rutasNuevas = rutasActuales.difference(rutasVistasVigentes);

      final nuevoEstado = EstadoBandejaTelegram(
        videos: List.unmodifiable(listaOrdenada),
        rutasNuevas: Set.unmodifiable(rutasNuevas),
        estaEscaneando: false,
      );
      estadoNotifier.value = nuevoEstado;
      return nuevoEstado;
    } catch (_) {
      estadoNotifier.value = estadoNotifier.value.copyWith(
        estaEscaneando: false,
      );
      return estadoNotifier.value;
    } finally {
      _escaneoEnCurso = false;
    }
  }

  /// Recorrido puro de disco ejecutado en un Isolate secundario.
  static List<ModeloVideo> _escanearCarpetasTelegramSync() {
    final encontrados = <ModeloVideo>[];
    final vistos = <String>{};

    void recorrer(Directory dir, int profundidad) {
      if (profundidad < 0) return;
      try {
        for (final entidad in dir.listSync(followLinks: false)) {
          final nombre = entidad.path.split(Platform.pathSeparator).last;
          if (nombre.startsWith('.')) continue;

          if (entidad is Directory) {
            recorrer(entidad, profundidad - 1);
          } else if (entidad is File) {
            final punto = nombre.lastIndexOf('.');
            if (punto == -1) continue;
            final ext = nombre.substring(punto + 1).toLowerCase();
            if (!ServicioAlmacenamientoVideo.extensionesSoportadas.contains(
              ext,
            )) {
              continue;
            }
            if (vistos.add(entidad.path)) {
              encontrados.add(ModeloVideo.desdeArchivo(entidad));
            }
          }
        }
      } catch (_) {}
    }

    for (final ruta in carpetasTelegramAndroid) {
      final dir = Directory(ruta);
      if (dir.existsSync()) {
        recorrer(dir, 2);
      }
    }

    return encontrados;
  }

  /// Marca todos los videos actualmente en la bandeja como vistos para apagar
  /// la iluminación del ícono superior hasta que lleguen videos nuevos.
  static Future<void> marcarActualesComoVistos() async {
    final actual = estadoNotifier.value;
    if (actual.rutasNuevas.isEmpty) return;

    final rutasActuales = actual.videos.map((v) => v.ruta).toSet();
    await _guardarRutasVistas(rutasActuales);
    estadoNotifier.value = actual.copyWith(rutasNuevas: const <String>{});
  }

  /// Mueve uno o varios videos desde la bandeja de Telegram directo a
  /// [directorioDestino] (rename O(1) sin duplicados; fallback stream si cambia volumen).
  static Future<ResultadoOperacionArchivo> moverVideosACarpeta({
    required List<ModeloVideo> videos,
    required String directorioDestino,
    String? nuevoNombreSinExtParaUnico,
  }) async {
    if (videos.isEmpty) {
      return const ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'No se seleccionaron videos',
      );
    }

    final dirDestino = Directory(directorioDestino);
    if (!await dirDestino.exists()) {
      try {
        await dirDestino.create(recursive: true);
      } catch (_) {
        return const ResultadoOperacionArchivo(
          exito: false,
          mensaje: 'La carpeta destino no existe',
        );
      }
    }

    if (videos.length == 1 &&
        nuevoNombreSinExtParaUnico != null &&
        nuevoNombreSinExtParaUnico.trim().isNotEmpty) {
      final error = ServicioGestorArchivos.validarNombre(
        nuevoNombreSinExtParaUnico,
      );
      if (error != null) {
        return ResultadoOperacionArchivo(exito: false, mensaje: error);
      }
    }

    final rutasNotificar = <String>[];
    var exitosos = 0;
    var fallidos = 0;
    String? ultimaRutaResultante;
    final dirDestinoNorm = p.normalize(directorioDestino);

    for (final video in videos) {
      final archivoOrigen = File(video.ruta);
      if (!await archivoOrigen.exists()) {
        fallidos++;
        continue;
      }

      String nombreDestino = p.basename(video.ruta);
      if (videos.length == 1 &&
          nuevoNombreSinExtParaUnico != null &&
          nuevoNombreSinExtParaUnico.trim().isNotEmpty) {
        final extOrig = p.extension(video.ruta);
        var limpio = nuevoNombreSinExtParaUnico.trim();
        if (extOrig.isNotEmpty &&
            limpio.toLowerCase().endsWith(extOrig.toLowerCase())) {
          limpio = limpio.substring(0, limpio.length - extOrig.length).trim();
        }
        if (limpio.isNotEmpty) {
          nombreDestino = '$limpio$extOrig';
        }
      }

      final dirOrigenNorm = p.normalize(p.dirname(video.ruta));
      if (dirOrigenNorm == dirDestinoNorm &&
          nombreDestino == p.basename(video.ruta)) {
        exitosos++;
        ultimaRutaResultante = video.ruta;
        continue;
      }

      try {
        final rutaDestino = await ServicioGestorArchivos.resolverRutaDisponible(
          directorioDestino,
          nombreDestino,
        );
        await _moverArchivoSeguro(archivoOrigen, rutaDestino);
        await ServicioPreferencias.migrarRutaVideo(video.ruta, rutaDestino);
        rutasNotificar
          ..add(video.ruta)
          ..add(rutaDestino);
        ultimaRutaResultante = rutaDestino;
        exitosos++;
      } catch (_) {
        fallidos++;
      }
    }

    if (exitosos > 0) {
      await registrarCarpetaRecienteDestino(directorioDestino);
      ServicioAlmacenamientoVideo.limpiarCache();
      await _notificarMediaScanner(rutasNotificar);
      ServicioGestorArchivos.versionArchivos.value++;
      await escanearBandeja();
    }

    if (exitosos == 0) {
      return const ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'No se pudo mover. Verifica el permiso de todos los archivos.',
        fallidos: 1,
      );
    }

    final nombreCarpeta = p.basename(directorioDestino);
    final sustantivo = exitosos == 1 ? 'video' : 'videos';
    final verbo = exitosos == 1 ? 'movido' : 'movidos';
    final detalleFallos = fallidos > 0 ? ' ($fallidos con error)' : '';

    return ResultadoOperacionArchivo(
      exito: true,
      mensaje: '$exitosos $sustantivo $verbo a "$nombreCarpeta"$detalleFallos',
      rutaResultante: ultimaRutaResultante,
      exitosos: exitosos,
      fallidos: fallidos,
    );
  }

  /// Elimina uno o varios videos de la bandeja de Telegram directamente del disco.
  static Future<ResultadoOperacionArchivo> eliminarVideos(
    List<ModeloVideo> videos,
  ) async {
    if (videos.isEmpty) {
      return const ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'No se seleccionaron videos',
      );
    }

    final rutasEliminadas = <String>[];
    var fallidos = 0;

    for (final video in videos) {
      try {
        final archivo = File(video.ruta);
        if (await archivo.exists()) {
          await archivo.delete();
        }
        rutasEliminadas.add(video.ruta);
      } catch (_) {
        fallidos++;
      }
    }

    if (rutasEliminadas.isNotEmpty) {
      ServicioAlmacenamientoVideo.limpiarCache();
      await _notificarMediaScanner(rutasEliminadas);
      ServicioGestorArchivos.versionArchivos.value++;
      await escanearBandeja();
    }

    if (rutasEliminadas.isEmpty) {
      return const ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'No se pudieron eliminar los archivos seleccionados',
        fallidos: 1,
      );
    }

    final cantidad = rutasEliminadas.length;
    final texto = cantidad == 1
        ? 'Video eliminado'
        : '$cantidad videos eliminados';
    final detalle = fallidos > 0 ? ' ($fallidos con error)' : '';

    return ResultadoOperacionArchivo(
      exito: true,
      mensaje: '$texto$detalle',
      exitosos: cantidad,
      fallidos: fallidos,
    );
  }

  /// Obtiene la lista de carpetas destino usadas recientemente (filtrando las que sigan existiendo).
  static Future<List<String>> obtenerCarpetasRecientesDestino() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_prefCarpetasRecientes);
      if (jsonStr == null || jsonStr.isEmpty) return const [];
      final dec = jsonDecode(jsonStr);
      if (dec is! List) return const [];

      final vigentes = <String>[];
      for (final item in dec) {
        final ruta = item.toString();
        if (ruta.isNotEmpty && await Directory(ruta).exists()) {
          vigentes.add(ruta);
        }
      }
      return vigentes;
    } catch (_) {
      return const [];
    }
  }

  /// Registra una carpeta destino en el historial de accesos rápidos.
  static Future<void> registrarCarpetaRecienteDestino(
    String rutaCarpeta,
  ) async {
    if (rutaCarpeta.trim().isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final actuales = await obtenerCarpetasRecientesDestino();
      final actualizada = <String>[
        rutaCarpeta,
        ...actuales.where((r) => r != rutaCarpeta),
      ];
      if (actualizada.length > _maxCarpetasRecientes) {
        actualizada.removeRange(_maxCarpetasRecientes, actualizada.length);
      }
      await prefs.setString(_prefCarpetasRecientes, jsonEncode(actualizada));
    } catch (_) {}
  }

  static Future<Set<String>> _leerRutasVistas() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_prefRutasVistas);
      if (jsonStr == null || jsonStr.isEmpty) return <String>{};
      final dec = jsonDecode(jsonStr);
      if (dec is List) {
        return dec.map((e) => e.toString()).toSet();
      }
    } catch (_) {}
    return <String>{};
  }

  static Future<void> _guardarRutasVistas(Set<String> rutas) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefRutasVistas, jsonEncode(rutas.toList()));
    } catch (_) {}
  }

  static Future<void> _moverArchivoSeguro(
    File origen,
    String rutaDestino,
  ) async {
    try {
      await origen.rename(rutaDestino);
    } on FileSystemException {
      final destino = File(rutaDestino);
      final sink = destino.openWrite();
      try {
        await sink.addStream(origen.openRead());
        await sink.flush();
      } catch (_) {
        try {
          await sink.close();
        } catch (_) {}
        if (await destino.exists()) {
          try {
            await destino.delete();
          } catch (_) {}
        }
        rethrow;
      } finally {
        await sink.close();
      }

      final tamOrigen = await origen.length();
      final tamDestino = await destino.length();
      if (tamOrigen != tamDestino) {
        if (await destino.exists()) {
          await destino.delete();
        }
        throw const FileSystemException('Copia incompleta al mover archivo');
      }
      await origen.delete();
    }
  }

  static Future<void> _notificarMediaScanner(List<String> rutas) async {
    if (!Platform.isAndroid || rutas.isEmpty) return;
    try {
      await _canalMetadatos.invokeMethod<bool>('notificarMediaScanner', {
        'rutas': rutas,
      });
    } catch (_) {}
  }
}
