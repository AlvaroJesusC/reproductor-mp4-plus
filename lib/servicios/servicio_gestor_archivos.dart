import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import 'servicio_almacenamiento_video.dart';
import 'servicio_preferencias.dart';

/// Tipo de operación pendiente en el portapapeles de archivos de la app.
enum OperacionPortapapeles {
  cortar,
  copiar;

  bool get esCortar => this == OperacionPortapapeles.cortar;
  bool get esCopiar => this == OperacionPortapapeles.copiar;
}

/// Estado inmutable del portapapeles de archivos (videos cortados o copiados).
@immutable
class PortapapelesArchivos {
  final OperacionPortapapeles operacion;
  final List<String> rutasOrigen;

  const PortapapelesArchivos({
    required this.operacion,
    required this.rutasOrigen,
  });

  bool get estaVacio => rutasOrigen.isEmpty;
  int get cantidad => rutasOrigen.length;

  bool contieneRuta(String ruta) => rutasOrigen.contains(ruta);

  String get descripcionCorta {
    final sustantivo = cantidad == 1 ? 'video' : 'videos';
    final accion = operacion.esCortar
        ? (cantidad == 1 ? 'cortado' : 'cortados')
        : (cantidad == 1 ? 'copiado' : 'copiados');
    return '$cantidad $sustantivo $accion';
  }
}

/// Resultado tipado de una operación del gestor de archivos.
@immutable
class ResultadoOperacionArchivo {
  final bool exito;
  final String mensaje;
  final String? rutaResultante;
  final int exitosos;
  final int fallidos;

  const ResultadoOperacionArchivo({
    required this.exito,
    required this.mensaje,
    this.rutaResultante,
    this.exitosos = 0,
    this.fallidos = 0,
  });
}

/// Servicio de organización local de archivos (renombrar carpetas y videos,
/// crear carpetas, cortar, copiar y pegar) con sincronización de preferencias,
/// portapapeles reactivo y notificación a Android MediaStore.
class ServicioGestorArchivos {
  static const MethodChannel _canalMetadatos = MethodChannel(
    'com.example.reproductormp4/metadatos',
  );

  /// Portapapeles global reactivo de videos cortados o copiados.
  static final ValueNotifier<PortapapelesArchivos?> portapapelesNotifier =
      ValueNotifier<PortapapelesArchivos?>(null);

  /// Contador reactivo que se incrementa tras cualquier modificación en disco
  /// para que todas las pestañas de la biblioteca se actualicen limpiamente.
  static final ValueNotifier<int> versionArchivos = ValueNotifier<int>(0);

  static final RegExp _caracteresInvalidos = RegExp(r'[\\/:*?"<>|\x00-\x1F]');

  @visibleForTesting
  static void reiniciarParaPruebas() {
    portapapelesNotifier.value = null;
    versionArchivos.value = 0;
  }

  /// Coloca una o varias rutas de video en el portapapeles en modo Cortar.
  static void cortarVideos(Iterable<String> rutas) {
    final limpias = rutas.where((r) => r.trim().isNotEmpty).toSet().toList();
    if (limpias.isEmpty) return;
    portapapelesNotifier.value = PortapapelesArchivos(
      operacion: OperacionPortapapeles.cortar,
      rutasOrigen: List.unmodifiable(limpias),
    );
  }

  /// Coloca una o varias rutas de video en el portapapeles en modo Copiar.
  static void copiarVideos(Iterable<String> rutas) {
    final limpias = rutas.where((r) => r.trim().isNotEmpty).toSet().toList();
    if (limpias.isEmpty) return;
    portapapelesNotifier.value = PortapapelesArchivos(
      operacion: OperacionPortapapeles.copiar,
      rutasOrigen: List.unmodifiable(limpias),
    );
  }

  /// Vacía el portapapeles de archivos actual.
  static void limpiarPortapapeles() {
    portapapelesNotifier.value = null;
  }

  /// Valida un nombre de carpeta o archivo antes de tocar el sistema de archivos.
  static String? validarNombre(String nombre) {
    final limpio = nombre.trim();
    if (limpio.isEmpty) {
      return 'Escribe un nombre válido';
    }
    if (limpio == '.' || limpio == '..') {
      return 'Ese nombre no está permitido';
    }
    if (limpio.length > 200) {
      return 'El nombre es demasiado largo';
    }
    if (_caracteresInvalidos.hasMatch(limpio)) {
      return r'No puede contener / \ : * ? " < > |';
    }
    return null;
  }

  /// Resuelve una ruta destino disponible dentro de [directorioDestino],
  /// agregando ` (1)`, ` (2)`, etc. antes de la extensión si ya existe un archivo.
  static Future<String> resolverRutaDisponible(
    String directorioDestino,
    String nombreArchivo,
  ) async {
    var candidata = p.join(directorioDestino, nombreArchivo);
    if (!await File(candidata).exists() && !await Directory(candidata).exists()) {
      return candidata;
    }

    final ext = p.extension(nombreArchivo);
    final base = ext.isNotEmpty
        ? nombreArchivo.substring(0, nombreArchivo.length - ext.length)
        : nombreArchivo;

    var contador = 1;
    while (contador < 10000) {
      final nuevoNombre = '$base ($contador)$ext';
      candidata = p.join(directorioDestino, nuevoNombre);
      if (!await File(candidata).exists() &&
          !await Directory(candidata).exists()) {
        return candidata;
      }
      contador++;
    }
    return p.join(
      directorioDestino,
      '${base}_${DateTime.now().millisecondsSinceEpoch}$ext',
    );
  }

  /// Crea una nueva subcarpeta dentro de [directorioPadre].
  static Future<ResultadoOperacionArchivo> crearCarpeta({
    required String directorioPadre,
    required String nombreCarpeta,
  }) async {
    final errorNombre = validarNombre(nombreCarpeta);
    if (errorNombre != null) {
      return ResultadoOperacionArchivo(exito: false, mensaje: errorNombre);
    }

    final padre = Directory(directorioPadre);
    if (!await padre.exists()) {
      return const ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'La carpeta contenedora no existe',
      );
    }

    final nombreLimpio = nombreCarpeta.trim();
    final nuevaRuta = p.join(directorioPadre, nombreLimpio);
    if (await Directory(nuevaRuta).exists() || await File(nuevaRuta).exists()) {
      return ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'Ya existe "$nombreLimpio" en esta carpeta',
      );
    }

    try {
      await Directory(nuevaRuta).create(recursive: false);
      ServicioAlmacenamientoVideo.limpiarCache();
      versionArchivos.value++;
      return ResultadoOperacionArchivo(
        exito: true,
        mensaje: 'Carpeta "$nombreLimpio" creada',
        rutaResultante: nuevaRuta,
        exitosos: 1,
      );
    } on FileSystemException catch (e) {
      return ResultadoOperacionArchivo(
        exito: false,
        mensaje: _traducirErrorSistema(e, 'No se pudo crear la carpeta'),
      );
    } catch (_) {
      return const ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'No se pudo crear la carpeta',
      );
    }
  }

  /// Renombra una carpeta existente y migra las rutas guardadas de todos los
  /// videos dentro de ella (progreso, favoritos, historial y carpeta raíz).
  static Future<ResultadoOperacionArchivo> renombrarCarpeta({
    required String rutaActual,
    required String nuevoNombre,
  }) async {
    final errorNombre = validarNombre(nuevoNombre);
    if (errorNombre != null) {
      return ResultadoOperacionArchivo(exito: false, mensaje: errorNombre);
    }

    final dirActual = Directory(rutaActual);
    if (!await dirActual.exists()) {
      return const ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'La carpeta ya no existe',
      );
    }

    final nombreLimpio = nuevoNombre.trim();
    final nombreActual = p.basename(rutaActual);
    if (nombreLimpio == nombreActual) {
      return ResultadoOperacionArchivo(
        exito: true,
        mensaje: 'Sin cambios en el nombre',
        rutaResultante: rutaActual,
        exitosos: 1,
      );
    }

    final padre = p.dirname(rutaActual);
    final nuevaRuta = p.join(padre, nombreLimpio);
    final esSoloCambioMayusculas =
        rutaActual.toLowerCase() == nuevaRuta.toLowerCase();

    if (!esSoloCambioMayusculas &&
        (await Directory(nuevaRuta).exists() || await File(nuevaRuta).exists())) {
      return ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'Ya existe una carpeta llamada "$nombreLimpio"',
      );
    }

    try {
      if (esSoloCambioMayusculas) {
        final rutaTemp = p.join(
          padre,
          '.tmp_rename_${DateTime.now().microsecondsSinceEpoch}',
        );
        final intermedio = await dirActual.rename(rutaTemp);
        await intermedio.rename(nuevaRuta);
      } else {
        await dirActual.rename(nuevaRuta);
      }

      await ServicioPreferencias.migrarPrefijoCarpeta(rutaActual, nuevaRuta);
      _actualizarRutasPortapapelesPorPrefijo(rutaActual, nuevaRuta);
      ServicioAlmacenamientoVideo.limpiarCache();
      await _notificarMediaScanner([rutaActual, nuevaRuta]);
      versionArchivos.value++;

      return ResultadoOperacionArchivo(
        exito: true,
        mensaje: 'Carpeta renombrada a "$nombreLimpio"',
        rutaResultante: nuevaRuta,
        exitosos: 1,
      );
    } on FileSystemException catch (e) {
      return ResultadoOperacionArchivo(
        exito: false,
        mensaje: _traducirErrorSistema(e, 'No se pudo renombrar la carpeta'),
      );
    } catch (_) {
      return const ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'No se pudo renombrar la carpeta',
      );
    }
  }

  /// Renombra un archivo de video preservando automáticamente su extensión
  /// original y migrando su progreso, duración, historial y estado favorito.
  static Future<ResultadoOperacionArchivo> renombrarVideo({
    required String rutaActual,
    required String nuevoNombreSinExtension,
  }) async {
    final errorNombre = validarNombre(nuevoNombreSinExtension);
    if (errorNombre != null) {
      return ResultadoOperacionArchivo(exito: false, mensaje: errorNombre);
    }

    final archivoActual = File(rutaActual);
    if (!await archivoActual.exists()) {
      return const ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'El archivo de video ya no existe',
      );
    }

    final extensionOriginal = p.extension(rutaActual);
    var nombreLimpio = nuevoNombreSinExtension.trim();
    if (extensionOriginal.isNotEmpty &&
        nombreLimpio.toLowerCase().endsWith(extensionOriginal.toLowerCase())) {
      nombreLimpio = nombreLimpio.substring(
        0,
        nombreLimpio.length - extensionOriginal.length,
      ).trim();
      final revalidacion = validarNombre(nombreLimpio);
      if (revalidacion != null) {
        return ResultadoOperacionArchivo(exito: false, mensaje: revalidacion);
      }
    }

    final nombreCompletoNuevo = '$nombreLimpio$extensionOriginal';
    final padre = p.dirname(rutaActual);
    final nuevaRuta = p.join(padre, nombreCompletoNuevo);

    if (nuevaRuta == rutaActual) {
      return ResultadoOperacionArchivo(
        exito: true,
        mensaje: 'Sin cambios en el nombre',
        rutaResultante: rutaActual,
        exitosos: 1,
      );
    }

    final esSoloCambioMayusculas =
        rutaActual.toLowerCase() == nuevaRuta.toLowerCase();
    if (!esSoloCambioMayusculas &&
        (await File(nuevaRuta).exists() || await Directory(nuevaRuta).exists())) {
      return ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'Ya existe un archivo llamado "$nombreCompletoNuevo"',
      );
    }

    try {
      if (esSoloCambioMayusculas) {
        final rutaTemp = p.join(
          padre,
          '.tmp_video_${DateTime.now().microsecondsSinceEpoch}$extensionOriginal',
        );
        final intermedio = await archivoActual.rename(rutaTemp);
        await intermedio.rename(nuevaRuta);
      } else {
        await archivoActual.rename(nuevaRuta);
      }

      await ServicioPreferencias.migrarRutaVideo(rutaActual, nuevaRuta);
      _actualizarRutaEnPortapapeles(rutaActual, nuevaRuta);
      ServicioAlmacenamientoVideo.limpiarCache();
      await _notificarMediaScanner([rutaActual, nuevaRuta]);
      versionArchivos.value++;

      return ResultadoOperacionArchivo(
        exito: true,
        mensaje: 'Video renombrado a "$nombreLimpio"',
        rutaResultante: nuevaRuta,
        exitosos: 1,
      );
    } on FileSystemException catch (e) {
      return ResultadoOperacionArchivo(
        exito: false,
        mensaje: _traducirErrorSistema(e, 'No se pudo renombrar el video'),
      );
    } catch (_) {
      return const ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'No se pudo renombrar el video',
      );
    }
  }

  /// Pega (mueve si es Cortar, duplica si es Copiar) los videos del portapapeles
  /// dentro de [directorioDestino].
  static Future<ResultadoOperacionArchivo> pegarPortapapelesEn(
    String directorioDestino,
  ) async {
    final portapapeles = portapapelesNotifier.value;
    if (portapapeles == null || portapapeles.estaVacio) {
      return const ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'No hay videos en el portapapeles',
      );
    }

    final dirDestino = Directory(directorioDestino);
    if (!await dirDestino.exists()) {
      return const ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'La carpeta destino no existe',
      );
    }

    final rutasNotificar = <String>[];
    final rutasRestantesCortar = <String>[];
    var exitosos = 0;
    var omitidosMismaCarpeta = 0;
    var fallidos = 0;
    String? ultimaRutaResultante;

    final dirDestinoNorm = p.normalize(directorioDestino);

    for (final rutaOrigen in portapapeles.rutasOrigen) {
      final archivoOrigen = File(rutaOrigen);
      if (!await archivoOrigen.exists()) {
        fallidos++;
        continue;
      }

      final nombreArchivo = p.basename(rutaOrigen);
      final dirOrigenNorm = p.normalize(p.dirname(rutaOrigen));

      if (portapapeles.operacion.esCortar && dirOrigenNorm == dirDestinoNorm) {
        omitidosMismaCarpeta++;
        continue;
      }

      try {
        final rutaDestino = await resolverRutaDisponible(
          directorioDestino,
          nombreArchivo,
        );

        if (portapapeles.operacion.esCortar) {
          await _moverArchivoSeguro(archivoOrigen, rutaDestino);
          await ServicioPreferencias.migrarRutaVideo(rutaOrigen, rutaDestino);
          rutasNotificar
            ..add(rutaOrigen)
            ..add(rutaDestino);
        } else {
          await _copiarArchivoStream(archivoOrigen, rutaDestino);
          final duracionConocida =
              await ServicioPreferencias.obtenerDuracionGuardada(rutaOrigen);
          if (duracionConocida > 0) {
            await ServicioPreferencias.guardarDuracionVideo(
              rutaDestino,
              duracionConocida,
            );
          }
          rutasNotificar.add(rutaDestino);
        }

        ultimaRutaResultante = rutaDestino;
        exitosos++;
      } catch (_) {
        fallidos++;
        if (portapapeles.operacion.esCortar) {
          rutasRestantesCortar.add(rutaOrigen);
        }
      }
    }

    if (portapapeles.operacion.esCortar) {
      if (rutasRestantesCortar.isEmpty) {
        limpiarPortapapeles();
      } else {
        portapapelesNotifier.value = PortapapelesArchivos(
          operacion: OperacionPortapapeles.cortar,
          rutasOrigen: List.unmodifiable(rutasRestantesCortar),
        );
      }
    }

    if (exitosos > 0) {
      ServicioAlmacenamientoVideo.limpiarCache();
      await _notificarMediaScanner(rutasNotificar);
      versionArchivos.value++;
    }

    if (exitosos == 0 && omitidosMismaCarpeta > 0 && fallidos == 0) {
      return const ResultadoOperacionArchivo(
        exito: true,
        mensaje: 'El video ya está en esta carpeta',
      );
    }

    if (exitosos == 0) {
      return const ResultadoOperacionArchivo(
        exito: false,
        mensaje: 'No se pudo completar la operación. Verifica el permiso de archivos.',
        fallidos: 1,
      );
    }

    final nombreCarpetaDestino = p.basename(directorioDestino);
    final accionTexto = portapapeles.operacion.esCortar
        ? (exitosos == 1 ? 'movido' : 'movidos')
        : (exitosos == 1 ? 'copiado' : 'copiados');
    final sustantivo = exitosos == 1 ? 'video' : 'videos';
    final detalleFallos = fallidos > 0 ? ' ($fallidos con error)' : '';

    return ResultadoOperacionArchivo(
      exito: true,
      mensaje:
          '$exitosos $sustantivo $accionTexto a "$nombreCarpetaDestino"$detalleFallos',
      rutaResultante: ultimaRutaResultante,
      exitosos: exitosos,
      fallidos: fallidos,
    );
  }

  /// Mueve un archivo intentando `rename` O(1) y cayendo a copia por stream +
  /// borrado seguro cuando origen y destino están en volúmenes distintos.
  static Future<void> _moverArchivoSeguro(
    File origen,
    String rutaDestino,
  ) async {
    try {
      await origen.rename(rutaDestino);
    } on FileSystemException {
      await _copiarArchivoStream(origen, rutaDestino);
      final tamOrigen = await origen.length();
      final archivoDestino = File(rutaDestino);
      final tamDestino = await archivoDestino.length();
      if (tamOrigen != tamDestino) {
        if (await archivoDestino.exists()) {
          await archivoDestino.delete();
        }
        throw const FileSystemException('Copia incompleta al mover archivo');
      }
      await origen.delete();
    }
  }

  /// Copia un archivo por stream asíncrono para mantener el hilo UI fluido
  /// incluso con películas grandes.
  static Future<void> _copiarArchivoStream(
    File origen,
    String rutaDestino,
  ) async {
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
  }

  static void _actualizarRutaEnPortapapeles(
    String rutaAnterior,
    String rutaNueva,
  ) {
    final actual = portapapelesNotifier.value;
    if (actual == null || !actual.contieneRuta(rutaAnterior)) return;
    final actualizadas = actual.rutasOrigen
        .map((r) => r == rutaAnterior ? rutaNueva : r)
        .toList(growable: false);
    portapapelesNotifier.value = PortapapelesArchivos(
      operacion: actual.operacion,
      rutasOrigen: List.unmodifiable(actualizadas),
    );
  }

  static void _actualizarRutasPortapapelesPorPrefijo(
    String carpetaAnterior,
    String carpetaNueva,
  ) {
    final actual = portapapelesNotifier.value;
    if (actual == null) return;
    final sep = carpetaAnterior.contains('\\') ? '\\' : '/';
    final prefijoAnt = carpetaAnterior.endsWith(sep)
        ? carpetaAnterior
        : '$carpetaAnterior$sep';
    final prefijoNuevo = carpetaNueva.endsWith(sep)
        ? carpetaNueva
        : '$carpetaNueva$sep';

    var cambio = false;
    final actualizadas = actual.rutasOrigen.map((r) {
      if (r.startsWith(prefijoAnt)) {
        cambio = true;
        return '$prefijoNuevo${r.substring(prefijoAnt.length)}';
      }
      return r;
    }).toList(growable: false);

    if (cambio) {
      portapapelesNotifier.value = PortapapelesArchivos(
        operacion: actual.operacion,
        rutasOrigen: List.unmodifiable(actualizadas),
      );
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

  static String _traducirErrorSistema(FileSystemException e, String fallback) {
    final msg = (e.osError?.message ?? e.message).toLowerCase();
    if (msg.contains('permission') || msg.contains('denied') || msg.contains('eperm')) {
      return 'Sin permiso de escritura. Activa "Acceso a todos los archivos".';
    }
    if (msg.contains('space') || msg.contains('enospc')) {
      return 'No hay espacio suficiente en el almacenamiento.';
    }
    if (msg.contains('exist')) {
      return 'Ya existe un elemento con ese nombre.';
    }
    return fallback;
  }
}
