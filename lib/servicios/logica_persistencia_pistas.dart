import 'package:flutter/foundation.dart';

import '../modelos/modelo_config_pistas_video.dart';
import '../modelos/modelo_pista_media.dart';

/// Acción exacta a ejecutar tras la apertura del archivo para reconciliar la
/// pista de audio sin provocar cortes innecesarios.
sealed class AccionRestauracionAudio {
  const AccionRestauracionAudio();
}

/// El demuxer aún no terminó de publicar las pistas; esperar el siguiente evento.
final class AudioEsperandoPistas extends AccionRestauracionAudio {
  const AudioEsperandoPistas();
}

/// La pista deseada ya está activa en libmpv (o no existe preferencia guardada):
/// NO enviar comandos para evitar cualquier corte o micro-pausa de audio.
final class AudioYaCoincide extends AccionRestauracionAudio {
  const AudioYaCoincide();
}

/// Seleccionar una pista concreta (solo si el ID cambió o desapareció).
final class AudioAplicarPista extends AccionRestauracionAudio {
  final PistaMedia pista;
  const AudioAplicarPista(this.pista);
}

/// Silenciar la pista de audio (`AudioTrack.no()`).
final class AudioSilenciar extends AccionRestauracionAudio {
  const AudioSilenciar();
}

/// Acción exacta a ejecutar tras la apertura del archivo para reconciliar los
/// subtítulos sin borrar el texto activo ni trabar la sincronización.
sealed class AccionRestauracionSubtitulo {
  const AccionRestauracionSubtitulo();
}

/// El demuxer aún no terminó de cargar el archivo/pistas; esperar sin cerrar la verificación.
final class SubtituloEsperandoPistas extends AccionRestauracionSubtitulo {
  const SubtituloEsperandoPistas();
}

/// El subtítulo deseado ya está activo o desactivado en libmpv: NO tocar `sid`.
final class SubtituloYaCoincide extends AccionRestauracionSubtitulo {
  const SubtituloYaCoincide();
}

/// Seleccionar una pista ya listada en `track-list`.
final class SubtituloAplicarPista extends AccionRestauracionSubtitulo {
  final PistaMedia pista;
  const SubtituloAplicarPista(this.pista);
}

/// Desactivar subtítulos (`SubtitleTrack.no()`).
final class SubtituloDesactivar extends AccionRestauracionSubtitulo {
  const SubtituloDesactivar();
}

/// Cargar y seleccionar un archivo de subtítulo externo (`sub-add <ruta> select <titulo>`).
final class SubtituloCargarExterno extends AccionRestauracionSubtitulo {
  final String rutaExterna;
  final String titulo;
  const SubtituloCargarExterno({
    required this.rutaExterna,
    required this.titulo,
  });
}

/// Resultado combinado de la evaluación post-apertura de audio y subtítulos.
@immutable
final class ResultadoReconciliacionPistas {
  final AccionRestauracionAudio accionAudio;
  final AccionRestauracionSubtitulo accionSubtitulo;

  const ResultadoReconciliacionPistas({
    required this.accionAudio,
    required this.accionSubtitulo,
  });
}

/// Lógica pura de caché y restauración fluida (sin cortes de audio ni trabado
/// de subtítulos) de pistas de audio y subtítulos por video en libmpv.
abstract final class LogicaPersistenciaPistas {
  /// Calcula las propiedades de libmpv (`aid`, `sid`, `sub-visibility`) que deben
  /// aplicarse **ANTES** de llamar a `open()`.
  ///
  /// Al fijar `aid`/`sid` antes de abrir el archivo, libmpv selecciona las pistas
  /// directamente en el arranque del demuxer y durante el seek `Media.start`:
  /// - Evita cualquier corte de audio por cambio de pista a mitad de reproducción.
  /// - Evita que los subtítulos se pierdan, parpadeen o se traben al reanudar.
  /// - Si `esAperturaInicial` es `true` y no hay configuración guardada, devuelve
  ///   un mapa vacío porque el pool precalentado ya viene limpio (`aid=auto`, `sid=auto`).
  static Map<String, String> calcularPropiedadesPreApertura({
    required ConfiguracionPistasVideo? config,
    required bool esAperturaInicial,
    bool subtituloExternoExiste = false,
  }) {
    final props = <String, String>{};

    // 1. Audio
    if (config != null && config.tieneAudioPersonalizado) {
      props['aid'] = config.audioSilenciado ? 'no' : config.audioId!.trim();
    } else if (!esAperturaInicial) {
      props['aid'] = 'auto';
    }

    // 2. Subtítulos y visibilidad nativa (para subtítulos PGS/VobSub de imagen)
    if (config != null && config.tieneSubtituloPersonalizado) {
      if (config.subtituloEsExterno) {
        if (subtituloExternoExiste) {
          // Mantener subtítulos incrustados apagados hasta que `sub-add` cargue el externo.
          props['sid'] = 'no';
          props['sub-visibility'] = 'no';
        } else if (!esAperturaInicial) {
          props['sid'] = 'auto';
          props['sub-visibility'] = 'no';
        }
      } else if (config.subtituloDesactivado) {
        props['sid'] = 'no';
        props['sub-visibility'] = 'no';
      } else {
        props['sid'] = config.subtituloId!.trim();
        props['sub-visibility'] = config.subtituloEsImagen ? 'yes' : 'no';
      }
    } else if (!esAperturaInicial) {
      props['sid'] = 'auto';
      props['sub-visibility'] = 'no';
    }

    return props;
  }

  /// Evalúa una sola vez tras la carga de pistas si libmpv ya abrió las pistas
  /// esperadas (en cuyo caso NO envía comandos) o si hace falta un respaldo.
  static ResultadoReconciliacionPistas evaluarReconciliacionPostApertura({
    required ConfiguracionPistasVideo? config,
    required EstadoPistasReproductor estadoActual,
    required bool motorListo,
    required bool audioYaResuelto,
    required bool subtituloYaResuelto,
    bool subtituloExternoExiste = false,
    String? aidMpvActual,
    String? sidMpvActual,
  }) {
    final accionAudio = audioYaResuelto
        ? const AudioYaCoincide()
        : _evaluarAudio(
            config: config,
            estadoActual: estadoActual,
            motorListo: motorListo,
            aidMpvActual: aidMpvActual,
          );

    final accionSub = subtituloYaResuelto
        ? const SubtituloYaCoincide()
        : _evaluarSubtitulo(
            config: config,
            estadoActual: estadoActual,
            motorListo: motorListo,
            subtituloExternoExiste: subtituloExternoExiste,
            sidMpvActual: sidMpvActual,
          );

    return ResultadoReconciliacionPistas(
      accionAudio: accionAudio,
      accionSubtitulo: accionSub,
    );
  }

  static AccionRestauracionAudio _evaluarAudio({
    required ConfiguracionPistasVideo? config,
    required EstadoPistasReproductor estadoActual,
    required bool motorListo,
    String? aidMpvActual,
  }) {
    if (config == null || !config.tieneAudioPersonalizado) {
      return const AudioYaCoincide();
    }

    if (config.audioSilenciado) {
      if (!motorListo) return const AudioEsperandoPistas();
      return estadoActual.audioSilenciado
          ? const AudioYaCoincide()
          : const AudioSilenciar();
    }

    if (estadoActual.pistasAudio.isEmpty) {
      return const AudioEsperandoPistas();
    }

    final aidNorm = _normalizarValorMpv(aidMpvActual);
    final objetivo = resolverPistaAudio(
      pistas: estadoActual.pistasAudio,
      config: config,
    );

    if (objetivo != null) {
      final aidIncompatible =
          aidNorm != null && aidNorm != 'auto' && aidNorm != objetivo.id;
      final yaActivo =
          !estadoActual.audioSilenciado &&
          estadoActual.audioActivoId == objetivo.id &&
          !aidIncompatible;
      return yaActivo ? const AudioYaCoincide() : AudioAplicarPista(objetivo);
    }

    // Respaldo de seguridad: si el archivo fue reemplazado y el ID guardado ya
    // no existe, evitar dejar el video sin audio por haber pre-fijado un `aid` inválido.
    final aidApuntaAInexistente =
        aidNorm != null &&
        aidNorm != 'auto' &&
        aidNorm != 'no' &&
        !estadoActual.pistasAudio.any((p) => p.id == aidNorm);
    if (estadoActual.audioSilenciado || aidApuntaAInexistente) {
      final respaldo =
          estadoActual.pistasAudio.where((p) => p.esPredeterminada).firstOrNull ??
          estadoActual.pistasAudio.first;
      return AudioAplicarPista(respaldo);
    }

    return const AudioYaCoincide();
  }

  static AccionRestauracionSubtitulo _evaluarSubtitulo({
    required ConfiguracionPistasVideo? config,
    required EstadoPistasReproductor estadoActual,
    required bool motorListo,
    required bool subtituloExternoExiste,
    String? sidMpvActual,
  }) {
    if (config == null || !config.tieneSubtituloPersonalizado) {
      return const SubtituloYaCoincide();
    }

    if (config.subtituloDesactivado) {
      if (!motorListo) return const SubtituloEsperandoPistas();
      return !estadoActual.tieneSubtituloActivo
          ? const SubtituloYaCoincide()
          : const SubtituloDesactivar();
    }

    if (config.subtituloEsExterno) {
      final ruta = config.subtituloRutaExterna?.trim();
      if (ruta == null || ruta.isEmpty || !subtituloExternoExiste) {
        return const SubtituloYaCoincide();
      }
      if (!motorListo) return const SubtituloEsperandoPistas();

      final rutaNorm = normalizarRuta(ruta);
      for (final pista in estadoActual.pistasSubtitulos) {
        final rutaPista = pista.rutaExterna;
        if (rutaPista != null && normalizarRuta(rutaPista) == rutaNorm) {
          final yaActiva =
              estadoActual.tieneSubtituloActivo &&
              estadoActual.subtituloActivoId == pista.id;
          return yaActiva
              ? const SubtituloYaCoincide()
              : SubtituloAplicarPista(pista);
        }
      }

      final titulo = (config.subtituloTitulo?.trim().isNotEmpty ?? false)
          ? config.subtituloTitulo!.trim()
          : extraerNombreArchivo(ruta);
      return SubtituloCargarExterno(rutaExterna: ruta, titulo: titulo);
    }

    // Subtítulo incrustado guardado
    if (estadoActual.pistasSubtitulos.isEmpty) {
      return const SubtituloEsperandoPistas();
    }

    final objetivo = resolverPistaSubtitulo(
      pistas: estadoActual.pistasSubtitulos,
      config: config,
    );
    if (objetivo == null) {
      return const SubtituloYaCoincide();
    }

    final sidNorm = _normalizarValorMpv(sidMpvActual);
    final sidIncompatible =
        sidNorm != null && sidNorm != 'auto' && sidNorm != objetivo.id;
    final yaActivo =
        estadoActual.tieneSubtituloActivo &&
        estadoActual.subtituloActivoId == objetivo.id &&
        !sidIncompatible;
    return yaActivo
        ? const SubtituloYaCoincide()
        : SubtituloAplicarPista(objetivo);
  }

  /// Encuentra la pista de audio coincidente priorizando ID estable y luego
  /// metadatos de idioma/título en caso de que el archivo haya cambiado de orden.
  static PistaMedia? resolverPistaAudio({
    required List<PistaMedia> pistas,
    required ConfiguracionPistasVideo config,
  }) {
    if (pistas.isEmpty || !config.tieneAudioPersonalizado || config.audioSilenciado) {
      return null;
    }
    return _resolverPistaPorPrioridad(
      pistas: pistas,
      idObjetivo: config.audioId,
      idiomaObjetivo: config.audioIdioma,
      tituloObjetivo: config.audioTitulo,
      preferirIncrustada: false,
    );
  }

  /// Encuentra la pista de subtítulo incrustada coincidente por ID o metadatos.
  static PistaMedia? resolverPistaSubtitulo({
    required List<PistaMedia> pistas,
    required ConfiguracionPistasVideo config,
  }) {
    if (pistas.isEmpty ||
        !config.tieneSubtituloPersonalizado ||
        config.subtituloDesactivado ||
        config.subtituloEsExterno) {
      return null;
    }
    return _resolverPistaPorPrioridad(
      pistas: pistas,
      idObjetivo: config.subtituloId,
      idiomaObjetivo: config.subtituloIdioma,
      tituloObjetivo: config.subtituloTitulo,
      preferirIncrustada: true,
    );
  }

  static PistaMedia? _resolverPistaPorPrioridad({
    required List<PistaMedia> pistas,
    required String? idObjetivo,
    required String? idiomaObjetivo,
    required String? tituloObjetivo,
    required bool preferirIncrustada,
  }) {
    final idLimpio = idObjetivo?.trim() ?? '';
    final langObj = _normalizarIdioma(idiomaObjetivo);
    final tituloObj = _normalizarTexto(tituloObjetivo);

    // 1. Coincidencia exacta por ID si los metadatos son compatibles
    if (idLimpio.isNotEmpty) {
      final porId = pistas.where((p) => p.id == idLimpio).firstOrNull;
      if (porId != null) {
        final langPista = _normalizarIdioma(porId.idioma);
        final langCompatible =
            langObj.isEmpty || langPista.isEmpty || langPista == langObj;
        final origenCompatible = !preferirIncrustada || !porId.esExterna;
        if (langCompatible && origenCompatible) {
          return porId;
        }
      }
    }

    final candidatas = preferirIncrustada
        ? pistas.where((p) => !p.esExterna).toList(growable: false)
        : pistas;
    final listaBusqueda = candidatas.isNotEmpty ? candidatas : pistas;

    // 2. Coincidencia exacta por idioma + título
    if (langObj.isNotEmpty && tituloObj.isNotEmpty) {
      for (final p in listaBusqueda) {
        if (_normalizarIdioma(p.idioma) == langObj &&
            _normalizarTexto(p.titulo) == tituloObj) {
          return p;
        }
      }
    }

    // 3. Coincidencia por título normalizado
    if (tituloObj.isNotEmpty) {
      for (final p in listaBusqueda) {
        if (_normalizarTexto(p.titulo) == tituloObj) {
          return p;
        }
      }
    }

    // 4. Coincidencia por idioma normalizado
    if (langObj.isNotEmpty) {
      for (final p in listaBusqueda) {
        if (_normalizarIdioma(p.idioma) == langObj) {
          return p;
        }
      }
    }

    // 5. Fallback por ID exacto si existía aunque cambiara el tag de idioma
    if (idLimpio.isNotEmpty) {
      return pistas.where((p) => p.id == idLimpio).firstOrNull;
    }

    return null;
  }

  /// Actualiza la configuración guardada al elegir una pista de audio (o `null` para silenciar),
  /// preservando intacta la preferencia previa de subtítulos.
  static ConfiguracionPistasVideo construirActualizacionAudio({
    required ConfiguracionPistasVideo? previa,
    required PistaMedia? pista,
    required int ahoraMs,
  }) {
    final base = previa ?? const ConfiguracionPistasVideo();
    if (pista == null) {
      return base.copiarCon(
        audioId: 'no',
        audioIdioma: null,
        audioTitulo: null,
        actualizadoEnMs: ahoraMs,
      );
    }
    return base.copiarCon(
      audioId: pista.id.trim(),
      audioIdioma: pista.idioma,
      audioTitulo: pista.titulo,
      actualizadoEnMs: ahoraMs,
    );
  }

  /// Actualiza la configuración guardada al elegir una pista de subtítulos (o `null` para desactivar),
  /// preservando intacta la preferencia previa de audio.
  static ConfiguracionPistasVideo construirActualizacionSubtitulo({
    required ConfiguracionPistasVideo? previa,
    required PistaMedia? pista,
    required int ahoraMs,
  }) {
    final base = previa ?? const ConfiguracionPistasVideo();
    if (pista == null) {
      return base.copiarCon(
        subtituloId: 'no',
        subtituloIdioma: null,
        subtituloTitulo: null,
        subtituloEsExterno: false,
        subtituloRutaExterna: null,
        subtituloEsImagen: false,
        actualizadoEnMs: ahoraMs,
      );
    }
    return base.copiarCon(
      subtituloId: pista.id.trim(),
      subtituloIdioma: pista.idioma,
      subtituloTitulo: pista.titulo,
      subtituloEsExterno: pista.esExterna && (pista.rutaExterna?.trim().isNotEmpty ?? false),
      subtituloRutaExterna: pista.esExterna ? pista.rutaExterna?.trim() : null,
      subtituloEsImagen: pista.esSubtituloImagen,
      actualizadoEnMs: ahoraMs,
    );
  }

  /// Actualiza la configuración guardada al cargar un archivo externo de subtítulos
  /// desde el selector de archivos, preservando la preferencia previa de audio.
  static ConfiguracionPistasVideo construirActualizacionSubtituloExterno({
    required ConfiguracionPistasVideo? previa,
    required String rutaExterna,
    required String? titulo,
    required int ahoraMs,
  }) {
    final base = previa ?? const ConfiguracionPistasVideo();
    final rutaLimpia = rutaExterna.trim();
    return base.copiarCon(
      subtituloId: null,
      subtituloIdioma: null,
      subtituloTitulo: (titulo?.trim().isNotEmpty ?? false)
          ? titulo!.trim()
          : extraerNombreArchivo(rutaLimpia),
      subtituloEsExterno: true,
      subtituloRutaExterna: rutaLimpia,
      subtituloEsImagen: false,
      actualizadoEnMs: ahoraMs,
    );
  }

  /// Normaliza rutas para comparaciones insensibles a separadores y mayúsculas.
  static String normalizarRuta(String ruta) {
    return ruta.trim().replaceAll('\\', '/').toLowerCase();
  }

  /// Extrae el nombre de archivo de una ruta Windows o POSIX.
  static String extraerNombreArchivo(String ruta) {
    final limpio = ruta.trim();
    if (limpio.isEmpty) return 'Subtítulo externo';
    final partes = limpio.split(RegExp(r'[/\\]'));
    for (var i = partes.length - 1; i >= 0; i--) {
      if (partes[i].trim().isNotEmpty) return partes[i].trim();
    }
    return limpio;
  }

  static String? _normalizarValorMpv(String? valor) {
    final limpio = (valor ?? '').trim().toLowerCase();
    if (limpio.isEmpty) return null;
    if (limpio == 'no' || limpio == 'false' || limpio == '0') return 'no';
    if (limpio == 'auto' || limpio == 'yes' || limpio == 'true') return 'auto';
    return valor!.trim();
  }

  static String _normalizarIdioma(String? idioma) {
    final limpio = (idioma ?? '').trim().toLowerCase().replaceAll('_', '-');
    if (limpio.isEmpty ||
        limpio == 'und' ||
        limpio == 'unknown' ||
        limpio == 'auto') {
      return '';
    }
    // Unificar ISO-639-1 e ISO-639-2 más frecuentes para matching resiliente.
    final base = limpio.split('-').first;
    return switch (base) {
      'es' || 'spa' => 'es',
      'en' || 'eng' => 'en',
      'ja' || 'jp' || 'jpn' => 'ja',
      'fr' || 'fra' || 'fre' => 'fr',
      'de' || 'deu' || 'ger' => 'de',
      'it' || 'ita' => 'it',
      'pt' || 'por' => 'pt',
      'ko' || 'kor' => 'ko',
      'zh' || 'zho' || 'chi' => 'zh',
      'ru' || 'rus' => 'ru',
      _ => limpio,
    };
  }

  static String _normalizarTexto(String? texto) {
    return (texto ?? '')
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ');
  }
}
