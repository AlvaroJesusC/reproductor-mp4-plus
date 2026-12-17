import 'dart:convert';
import 'dart:math' as math;

/// Esquina de pantalla donde se muestra el aviso compacto "A continuación".
enum PosicionAvisoSiguiente {
  arribaDerecha(
    clave: 'arriba_derecha',
    etiqueta: 'Arriba der.',
    etiquetaLarga: 'Esquina superior derecha',
  ),
  arribaIzquierda(
    clave: 'arriba_izquierda',
    etiqueta: 'Arriba izq.',
    etiquetaLarga: 'Esquina superior izquierda',
  ),
  abajoDerecha(
    clave: 'abajo_derecha',
    etiqueta: 'Abajo der.',
    etiquetaLarga: 'Esquina inferior derecha',
  ),
  abajoIzquierda(
    clave: 'abajo_izquierda',
    etiqueta: 'Abajo izq.',
    etiquetaLarga: 'Esquina inferior izquierda',
  );

  final String clave;
  final String etiqueta;
  final String etiquetaLarga;

  const PosicionAvisoSiguiente({
    required this.clave,
    required this.etiqueta,
    required this.etiquetaLarga,
  });

  bool get esSuperior =>
      this == PosicionAvisoSiguiente.arribaDerecha ||
      this == PosicionAvisoSiguiente.arribaIzquierda;

  bool get esDerecha =>
      this == PosicionAvisoSiguiente.arribaDerecha ||
      this == PosicionAvisoSiguiente.abajoDerecha;

  static PosicionAvisoSiguiente desdeClave(String? clave) {
    for (final pos in values) {
      if (pos.clave == clave) return pos;
    }
    return PosicionAvisoSiguiente.arribaDerecha;
  }
}

/// Configuración persistible e inmutable para el aviso flotante "A continuación"
/// con presentación de frames aleatorios y barra de duración inferior.
class ConfigAvisoSiguienteVideo {
  static const int segundosAntesMin = 30;
  static const int segundosAntesMax = 600;
  static const int segundosAntesPaso = 30;
  static const int segundosAntesPorDefecto = 240; // 4 minutos

  static const int framesMin = 4;
  static const int framesMax = 16;
  static const int framesPorDefecto = 8;

  static const double segundosPorFrameMin = 0.5;
  static const double segundosPorFrameMax = 4.0;
  static const double segundosPorFramePaso = 0.5;
  static const double segundosPorFramePorDefecto = 2.0;

  /// Espera fija tras mostrar el último frame aleatorio antes de ocultar el aviso.
  static const int segundosCierreFinal = 2;

  static const ConfigAvisoSiguienteVideo porDefecto = ConfigAvisoSiguienteVideo();

  final bool activo;
  final int segundosAntesDelFinal;
  final PosicionAvisoSiguiente posicion;
  final int cantidadFrames;
  final double segundosPorFrame;

  const ConfigAvisoSiguienteVideo({
    this.activo = true,
    this.segundosAntesDelFinal = segundosAntesPorDefecto,
    this.posicion = PosicionAvisoSiguiente.arribaDerecha,
    this.cantidadFrames = framesPorDefecto,
    this.segundosPorFrame = segundosPorFramePorDefecto,
  });

  /// Duración de exhibición de cada frame en la presentación.
  Duration get duracionPorFrame =>
      Duration(milliseconds: (segundosPorFrame * 1000).round());

  /// Duración total en pantalla del anuncio: `(cantidadFrames * segundosPorFrame) + 2 s`.
  Duration get duracionTotalAnuncio => Duration(
    milliseconds:
        ((cantidadFrames * segundosPorFrame + segundosCierreFinal) * 1000)
            .round(),
  );

  /// Duración total formateada en segundos limpios (ej. `18 s` o `14.5 s`).
  String get etiquetaDuracionTotal {
    final totalSeg = cantidadFrames * segundosPorFrame + segundosCierreFinal;
    if ((totalSeg - totalSeg.roundToDouble()).abs() < 0.05) {
      return '${totalSeg.round()} s';
    }
    return '${totalSeg.toStringAsFixed(1)} s';
  }

  /// Etiqueta legible del intervalo entre frames (ej. `2.0 s` o `0.5 s`).
  String get etiquetaSegundosPorFrame => '${segundosPorFrame.toStringAsFixed(1)} s';

  /// Etiqueta legible del tiempo restante para disparar el aviso (ej. `4 min`, `1 min 30 s`, `30 s`).
  String get etiquetaTiempoAntes => formatearSegundosAntes(segundosAntesDelFinal);

  /// Resumen compacto para mostrar en la fila de Ajustes.
  String get resumenCorto {
    if (!activo) return 'Desactivado';
    return '$etiquetaTiempoAntes · ${cantidadFrames}f';
  }

  static String formatearSegundosAntes(int segundos) {
    final clamp = segundos.clamp(segundosAntesMin, segundosAntesMax);
    final mins = clamp ~/ 60;
    final segs = clamp % 60;
    if (mins == 0) return '$segs s';
    if (segs == 0) return '$mins min';
    return '$mins min $segs s';
  }

  ConfigAvisoSiguienteVideo copiarCon({
    bool? activo,
    int? segundosAntesDelFinal,
    PosicionAvisoSiguiente? posicion,
    int? cantidadFrames,
    double? segundosPorFrame,
  }) {
    return ConfigAvisoSiguienteVideo(
      activo: activo ?? this.activo,
      segundosAntesDelFinal:
          segundosAntesDelFinal ?? this.segundosAntesDelFinal,
      posicion: posicion ?? this.posicion,
      cantidadFrames: cantidadFrames ?? this.cantidadFrames,
      segundosPorFrame: segundosPorFrame ?? this.segundosPorFrame,
    ).normalizar();
  }

  /// Normaliza todos los rangos y pasos para blindar valores corruptos o antiguos.
  ConfigAvisoSiguienteVideo normalizar() {
    final segNorm =
        ((segundosAntesDelFinal / segundosAntesPaso).round() *
                segundosAntesPaso)
            .clamp(segundosAntesMin, segundosAntesMax);
    final framesNorm = cantidadFrames.clamp(framesMin, framesMax);
    final spfCrudo = segundosPorFrame.isNaN || segundosPorFrame.isInfinite
        ? segundosPorFramePorDefecto
        : segundosPorFrame;
    final spfNorm =
        ((spfCrudo / segundosPorFramePaso).round() * segundosPorFramePaso)
            .clamp(segundosPorFrameMin, segundosPorFrameMax)
            .toDouble();

    return ConfigAvisoSiguienteVideo(
      activo: activo,
      segundosAntesDelFinal: segNorm,
      posicion: posicion,
      cantidadFrames: framesNorm,
      segundosPorFrame: spfNorm,
    );
  }

  String aJson() {
    return jsonEncode(<String, Object>{
      'activo': activo,
      'segundosAntesDelFinal': segundosAntesDelFinal,
      'posicion': posicion.clave,
      'cantidadFrames': cantidadFrames,
      'segundosPorFrame': segundosPorFrame,
    });
  }

  static ConfigAvisoSiguienteVideo desdeJson(String? raw) {
    if (raw == null || raw.isEmpty) return porDefecto;
    try {
      final dec = jsonDecode(raw);
      if (dec is! Map) return porDefecto;
      return ConfigAvisoSiguienteVideo(
        activo: dec['activo'] is bool ? dec['activo'] as bool : true,
        segundosAntesDelFinal: dec['segundosAntesDelFinal'] is num
            ? (dec['segundosAntesDelFinal'] as num).round()
            : segundosAntesPorDefecto,
        posicion: PosicionAvisoSiguiente.desdeClave(dec['posicion']?.toString()),
        cantidadFrames: dec['cantidadFrames'] is num
            ? (dec['cantidadFrames'] as num).round()
            : framesPorDefecto,
        segundosPorFrame: dec['segundosPorFrame'] is num
            ? (dec['segundosPorFrame'] as num).toDouble()
            : segundosPorFramePorDefecto,
      ).normalizar();
    } catch (_) {
      return porDefecto;
    }
  }

  /// Determina si corresponde disparar el aviso "A continuación" en la posición actual.
  ///
  /// - No se dispara en videos muy cortos (`<= 15 s`), durante los primeros `3 s`
  ///   ni en los últimos `6 s` (donde toma protagonismo el overlay de autoplay).
  /// - Si el video dura menos que [segundosAntesDelFinal], limita el disparo al
  ///   último 35% para evitar que aparezca apenas inicia el clip.
  static bool debeDispararAviso({
    required int posicionMs,
    required int duracionMs,
    required ConfigAvisoSiguienteVideo config,
  }) {
    if (!config.activo || duracionMs <= 15000 || posicionMs < 3000) {
      return false;
    }
    final restanteMs = duracionMs - posicionMs;
    if (restanteMs <= 6000) return false;

    final umbralConfigMs = config.segundosAntesDelFinal * 1000;
    final limitePorDuracionMs = (duracionMs * 0.35).round();
    final umbralEfectivoMs = math.min(umbralConfigMs, limitePorDuracionMs);

    return restanteMs <= umbralEfectivoMs;
  }

  /// Genera [cantidad] marcas de tiempo aleatorias distribuidas de forma
  /// estratificada entre el 8% y el 88% del siguiente video y las baraja,
  /// logrando variedad real de escenas sin repetir fotogramas negros de intro/outro.
  static List<int> generarTimestampsAleatorios({
    required int duracionMs,
    required int cantidad,
    math.Random? random,
  }) {
    final total = cantidad.clamp(framesMin, framesMax);
    final rng = random ?? math.Random();

    final inicioMs = duracionMs > 12000 ? (duracionMs * 0.08).round() : 2000;
    final finMs = duracionMs > 12000 ? (duracionMs * 0.88).round() : 90000;
    final rangoTotal = math.max(total * 1000, finMs - inicioMs);
    final anchoSegmento = rangoTotal / total;

    final timestamps = <int>[];
    for (var i = 0; i < total; i++) {
      final segInicio = inicioMs + (i * anchoSegmento);
      final desplazamiento = rng.nextDouble() * anchoSegmento;
      final marcaMs = (segInicio + desplazamiento).round().clamp(
        1000,
        duracionMs > 2000 ? duracionMs - 1000 : finMs,
      );
      timestamps.add(marcaMs);
    }

    timestamps.shuffle(rng);
    return timestamps;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ConfigAvisoSiguienteVideo &&
            other.activo == activo &&
            other.segundosAntesDelFinal == segundosAntesDelFinal &&
            other.posicion == posicion &&
            other.cantidadFrames == cantidadFrames &&
            (other.segundosPorFrame - segundosPorFrame).abs() < 0.001);
  }

  @override
  int get hashCode => Object.hash(
    activo,
    segundosAntesDelFinal,
    posicion,
    cantidadFrames,
    (segundosPorFrame * 10).round(),
  );
}
