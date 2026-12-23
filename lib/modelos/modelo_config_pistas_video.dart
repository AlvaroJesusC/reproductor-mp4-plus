import 'package:flutter/foundation.dart';

/// Configuración persistida por video para las pistas de audio y subtítulos.
///
/// Permite recordar de forma independiente qué pista de audio (o silencio) y
/// qué pista de subtítulos (incrustada, externa o desactivada) eligió el usuario
/// para un archivo concreto y restaurarla desde el fotograma 0 al volver al video.
@immutable
final class ConfiguracionPistasVideo {
  static const Object _sinCambio = Object();

  /// ID de pista de audio elegida (`'1'`, `'2'`, `'no'`), o `null` si no se personalizó.
  final String? audioId;

  /// Código ISO de idioma de la pista de audio (respaldo si cambia el índice en el contenedor).
  final String? audioIdioma;

  /// Título visible de la pista de audio (respaldo si cambia el índice en el contenedor).
  final String? audioTitulo;

  /// ID de pista de subtítulos elegida (`'1'`, `'2'`, `'no'`), o `null` si no se personalizó.
  final String? subtituloId;

  /// Código ISO de idioma de la pista de subtítulos.
  final String? subtituloIdioma;

  /// Título visible de la pista de subtítulos o nombre del archivo externo.
  final String? subtituloTitulo;

  /// Indica si el subtítulo guardado proviene de un archivo externo (`.srt`, `.ass`, `.vtt`).
  final bool subtituloEsExterno;

  /// Ruta absoluta del archivo de subtítulo externo cuando [subtituloEsExterno] es `true`.
  final String? subtituloRutaExterna;

  /// Indica si el subtítulo guardado es basado en mapa de bits (PGS/VobSub/DVB)
  /// y requiere `sub-visibility=yes` nativo en libmpv.
  final bool subtituloEsImagen;

  /// Marca temporal en milisegundos (epoch UTC) usada para limpieza LRU de la caché.
  final int actualizadoEnMs;

  const ConfiguracionPistasVideo({
    this.audioId,
    this.audioIdioma,
    this.audioTitulo,
    this.subtituloId,
    this.subtituloIdioma,
    this.subtituloTitulo,
    this.subtituloEsExterno = false,
    this.subtituloRutaExterna,
    this.subtituloEsImagen = false,
    this.actualizadoEnMs = 0,
  });

  /// Indica si el usuario eligió explícitamente una pista de audio (o silenciarlo).
  bool get tieneAudioPersonalizado {
    final limpio = audioId?.trim().toLowerCase() ?? '';
    return limpio.isNotEmpty && limpio != 'auto';
  }

  /// Indica si el usuario silenció explícitamente la pista de audio (`aid=no`).
  bool get audioSilenciado {
    final limpio = audioId?.trim().toLowerCase() ?? '';
    return limpio == 'no' || limpio == 'false';
  }

  /// Indica si el usuario eligió explícitamente una pista de subtítulos,
  /// un archivo externo o desactivarlos (`sid=no`).
  bool get tieneSubtituloPersonalizado {
    if (subtituloEsExterno) {
      return (subtituloRutaExterna?.trim().isNotEmpty ?? false);
    }
    final limpio = subtituloId?.trim().toLowerCase() ?? '';
    return limpio.isNotEmpty && limpio != 'auto';
  }

  /// Indica si el usuario desactivó explícitamente los subtítulos (`sid=no`).
  bool get subtituloDesactivado {
    if (subtituloEsExterno) return false;
    final limpio = subtituloId?.trim().toLowerCase() ?? '';
    return limpio == 'no' || limpio == 'false';
  }

  /// Devuelve `true` si existe al menos una preferencia de audio o subtítulos.
  bool get tienePersonalizacion =>
      tieneAudioPersonalizado || tieneSubtituloPersonalizado;

  /// Crea una copia actualizando selectivamente campos (incluso a `null`).
  ConfiguracionPistasVideo copiarCon({
    Object? audioId = _sinCambio,
    Object? audioIdioma = _sinCambio,
    Object? audioTitulo = _sinCambio,
    Object? subtituloId = _sinCambio,
    Object? subtituloIdioma = _sinCambio,
    Object? subtituloTitulo = _sinCambio,
    bool? subtituloEsExterno,
    Object? subtituloRutaExterna = _sinCambio,
    bool? subtituloEsImagen,
    int? actualizadoEnMs,
  }) {
    return ConfiguracionPistasVideo(
      audioId: identical(audioId, _sinCambio)
          ? this.audioId
          : audioId as String?,
      audioIdioma: identical(audioIdioma, _sinCambio)
          ? this.audioIdioma
          : audioIdioma as String?,
      audioTitulo: identical(audioTitulo, _sinCambio)
          ? this.audioTitulo
          : audioTitulo as String?,
      subtituloId: identical(subtituloId, _sinCambio)
          ? this.subtituloId
          : subtituloId as String?,
      subtituloIdioma: identical(subtituloIdioma, _sinCambio)
          ? this.subtituloIdioma
          : subtituloIdioma as String?,
      subtituloTitulo: identical(subtituloTitulo, _sinCambio)
          ? this.subtituloTitulo
          : subtituloTitulo as String?,
      subtituloEsExterno: subtituloEsExterno ?? this.subtituloEsExterno,
      subtituloRutaExterna: identical(subtituloRutaExterna, _sinCambio)
          ? this.subtituloRutaExterna
          : subtituloRutaExterna as String?,
      subtituloEsImagen: subtituloEsImagen ?? this.subtituloEsImagen,
      actualizadoEnMs: actualizadoEnMs ?? this.actualizadoEnMs,
    );
  }

  /// Serializa de forma compacta omitiendo campos vacíos o por defecto.
  Map<String, dynamic> aMapa() {
    final mapa = <String, dynamic>{};
    if (audioId != null && audioId!.trim().isNotEmpty) {
      mapa['aId'] = audioId!.trim();
    }
    if (audioIdioma != null && audioIdioma!.trim().isNotEmpty) {
      mapa['aLang'] = audioIdioma!.trim();
    }
    if (audioTitulo != null && audioTitulo!.trim().isNotEmpty) {
      mapa['aTitle'] = audioTitulo!.trim();
    }
    if (subtituloId != null && subtituloId!.trim().isNotEmpty) {
      mapa['sId'] = subtituloId!.trim();
    }
    if (subtituloIdioma != null && subtituloIdioma!.trim().isNotEmpty) {
      mapa['sLang'] = subtituloIdioma!.trim();
    }
    if (subtituloTitulo != null && subtituloTitulo!.trim().isNotEmpty) {
      mapa['sTitle'] = subtituloTitulo!.trim();
    }
    if (subtituloEsExterno) {
      mapa['sExt'] = true;
    }
    if (subtituloRutaExterna != null &&
        subtituloRutaExterna!.trim().isNotEmpty) {
      mapa['sPath'] = subtituloRutaExterna!.trim();
    }
    if (subtituloEsImagen) {
      mapa['sImg'] = true;
    }
    if (actualizadoEnMs > 0) {
      mapa['ts'] = actualizadoEnMs;
    }
    return mapa;
  }

  /// Reconstruye una instancia desde un mapa JSON persistido, devolviendo `null`
  /// si los datos están corruptos o no contienen ninguna preferencia válida.
  static ConfiguracionPistasVideo? desdeMapa(Map<String, dynamic>? mapa) {
    if (mapa == null || mapa.isEmpty) return null;

    String? leerTexto(String clave) {
      final raw = mapa[clave]?.toString().trim();
      if (raw == null || raw.isEmpty) return null;
      return raw;
    }

    bool leerBool(String clave) {
      final raw = mapa[clave];
      if (raw is bool) return raw;
      if (raw is num) return raw != 0;
      if (raw is String) {
        final v = raw.trim().toLowerCase();
        return v == 'true' || v == '1' || v == 'yes';
      }
      return false;
    }

    int leerInt(String clave) {
      final raw = mapa[clave];
      if (raw is int) return raw;
      if (raw is num) return raw.toInt();
      if (raw is String) return int.tryParse(raw.trim()) ?? 0;
      return 0;
    }

    final config = ConfiguracionPistasVideo(
      audioId: leerTexto('aId'),
      audioIdioma: leerTexto('aLang'),
      audioTitulo: leerTexto('aTitle'),
      subtituloId: leerTexto('sId'),
      subtituloIdioma: leerTexto('sLang'),
      subtituloTitulo: leerTexto('sTitle'),
      subtituloEsExterno: leerBool('sExt'),
      subtituloRutaExterna: leerTexto('sPath'),
      subtituloEsImagen: leerBool('sImg'),
      actualizadoEnMs: leerInt('ts'),
    );

    return config.tienePersonalizacion ? config : null;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ConfiguracionPistasVideo &&
            other.audioId == audioId &&
            other.audioIdioma == audioIdioma &&
            other.audioTitulo == audioTitulo &&
            other.subtituloId == subtituloId &&
            other.subtituloIdioma == subtituloIdioma &&
            other.subtituloTitulo == subtituloTitulo &&
            other.subtituloEsExterno == subtituloEsExterno &&
            other.subtituloRutaExterna == subtituloRutaExterna &&
            other.subtituloEsImagen == subtituloEsImagen &&
            other.actualizadoEnMs == actualizadoEnMs);
  }

  @override
  int get hashCode => Object.hash(
    audioId,
    audioIdioma,
    audioTitulo,
    subtituloId,
    subtituloIdioma,
    subtituloTitulo,
    subtituloEsExterno,
    subtituloRutaExterna,
    subtituloEsImagen,
    actualizadoEnMs,
  );
}
