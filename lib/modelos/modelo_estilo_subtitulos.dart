import 'dart:convert';
import 'dart:ui' show Color;

/// Preset cromático seguro para el texto de subtítulos renderizados por `libmpv`.
final class PresetColorSubtitulo {
  final String nombre;
  final String hexMpv;
  final Color color;

  const PresetColorSubtitulo({
    required this.nombre,
    required this.hexMpv,
    required this.color,
  });
}

/// Configuración inmutable de estilizado de subtítulos en tiempo real para `libmpv`.
final class EstiloSubtitulos {
  static const double escalaMin = 0.65;
  static const double escalaMax = 1.75;
  static const double escalaPorDefecto = 1.0;

  static const int posicionMin = 60;
  static const int posicionMax = 100;
  static const int posicionPorDefecto = 95;

  static const double opacidadFondoMin = 0.0;
  static const double opacidadFondoMax = 0.85;
  static const double opacidadFondoPorDefecto = 0.0;

  static const double grosorBordeMin = 0.0;
  static const double grosorBordeMax = 4.5;
  static const double grosorBordePorDefecto = 2.5;

  static const String colorTextoPorDefecto = '#FFFFFFFF';

  static const List<PresetColorSubtitulo> coloresDisponibles = [
    PresetColorSubtitulo(
      nombre: 'Blanco',
      hexMpv: '#FFFFFFFF',
      color: Color(0xFFFFFFFF),
    ),
    PresetColorSubtitulo(
      nombre: 'Amarillo',
      hexMpv: '#FFFFD54F',
      color: Color(0xFFFFD54F),
    ),
    PresetColorSubtitulo(
      nombre: 'Cian',
      hexMpv: '#FF64FFDA',
      color: Color(0xFF64FFDA),
    ),
    PresetColorSubtitulo(
      nombre: 'Verde',
      hexMpv: '#FFB9F6CA',
      color: Color(0xFFB9F6CA),
    ),
  ];

  /// Factor de escala del texto (`sub-scale`, por defecto `1.0`).
  final double escala;

  /// Posición vertical en porcentaje (`sub-pos`, `60..100`, `100` = borde inferior).
  final int posicionVertical;

  /// Opacidad de la caja de fondo negra (`0.0` = transparente, `0.85` = alto contraste).
  final double opacidadFondo;

  /// Grosor del contorno negro de las letras (`sub-border-size`, `0.0..4.5`).
  final double grosorBorde;

  /// Color del texto en formato `#AARRGGBB` compatible con `libmpv`.
  final String colorTextoHex;

  const EstiloSubtitulos({
    this.escala = escalaPorDefecto,
    this.posicionVertical = posicionPorDefecto,
    this.opacidadFondo = opacidadFondoPorDefecto,
    this.grosorBorde = grosorBordePorDefecto,
    this.colorTextoHex = colorTextoPorDefecto,
  });

  static const EstiloSubtitulos porDefecto = EstiloSubtitulos();

  bool get esPorDefecto =>
      (escala - escalaPorDefecto).abs() < 0.01 &&
      posicionVertical == posicionPorDefecto &&
      (opacidadFondo - opacidadFondoPorDefecto).abs() < 0.01 &&
      (grosorBorde - grosorBordePorDefecto).abs() < 0.05 &&
      colorTextoHex.toUpperCase() == colorTextoPorDefecto;

  EstiloSubtitulos normalizar() {
    final escalaNorm = (escala.isNaN || escala.isInfinite)
        ? escalaPorDefecto
        : escala.clamp(escalaMin, escalaMax).toDouble();
    final posNorm = posicionVertical.clamp(posicionMin, posicionMax);
    final fondoNorm = (opacidadFondo.isNaN || opacidadFondo.isInfinite)
        ? opacidadFondoPorDefecto
        : opacidadFondo.clamp(opacidadFondoMin, opacidadFondoMax).toDouble();
    final bordeNorm = (grosorBorde.isNaN || grosorBorde.isInfinite)
        ? grosorBordePorDefecto
        : grosorBorde.clamp(grosorBordeMin, grosorBordeMax).toDouble();
    final colorValido = coloresDisponibles.any(
      (c) => c.hexMpv.toUpperCase() == colorTextoHex.toUpperCase(),
    )
        ? colorTextoHex.toUpperCase()
        : colorTextoPorDefecto;

    return EstiloSubtitulos(
      escala: double.parse(escalaNorm.toStringAsFixed(2)),
      posicionVertical: posNorm,
      opacidadFondo: double.parse(fondoNorm.toStringAsFixed(2)),
      grosorBorde: double.parse(bordeNorm.toStringAsFixed(1)),
      colorTextoHex: colorValido,
    );
  }

  EstiloSubtitulos copiarCon({
    double? escala,
    int? posicionVertical,
    double? opacidadFondo,
    double? grosorBorde,
    String? colorTextoHex,
  }) {
    return EstiloSubtitulos(
      escala: escala ?? this.escala,
      posicionVertical: posicionVertical ?? this.posicionVertical,
      opacidadFondo: opacidadFondo ?? this.opacidadFondo,
      grosorBorde: grosorBorde ?? this.grosorBorde,
      colorTextoHex: colorTextoHex ?? this.colorTextoHex,
    ).normalizar();
  }

  /// Color Flutter correspondiente a [colorTextoHex].
  Color get colorTexto {
    for (final preset in coloresDisponibles) {
      if (preset.hexMpv.toUpperCase() == colorTextoHex.toUpperCase()) {
        return preset.color;
      }
    }
    final limpio = colorTextoHex.replaceFirst('#', '');
    final parsed = int.tryParse(limpio, radix: 16);
    if (parsed != null && limpio.length == 8) {
      return Color(parsed);
    }
    return const Color(0xFFFFFFFF);
  }

  /// Devuelve el mapa de propiedades `libmpv` listas para `setProperty`.
  Map<String, String> aPropiedadesMpv() {
    final norm = normalizar();
    final alphaHex = (norm.opacidadFondo * 255)
        .round()
        .clamp(0, 255)
        .toRadixString(16)
        .padLeft(2, '0')
        .toUpperCase();
    return <String, String>{
      'sub-scale': norm.escala.toStringAsFixed(2),
      'sub-pos': norm.posicionVertical.toString(),
      'sub-color': norm.colorTextoHex,
      'sub-back-color': '#${alphaHex}000000',
      'sub-border-size': norm.grosorBorde.toStringAsFixed(1),
    };
  }

  /// Propiedades nativas por defecto para restaurar `libmpv` al desactivar el estilizado.
  static Map<String, String> propiedadesMpvPorDefecto() =>
      porDefecto.aPropiedadesMpv();

  Map<String, dynamic> aMapa() => <String, dynamic>{
        'escala': escala,
        'posicionVertical': posicionVertical,
        'opacidadFondo': opacidadFondo,
        'grosorBorde': grosorBorde,
        'colorTextoHex': colorTextoHex,
      };

  String aJson() => jsonEncode(aMapa());

  factory EstiloSubtitulos.desdeMapa(Map<String, dynamic> mapa) {
    return EstiloSubtitulos(
      escala: (mapa['escala'] as num?)?.toDouble() ?? escalaPorDefecto,
      posicionVertical:
          (mapa['posicionVertical'] as num?)?.toInt() ?? posicionPorDefecto,
      opacidadFondo:
          (mapa['opacidadFondo'] as num?)?.toDouble() ??
          opacidadFondoPorDefecto,
      grosorBorde:
          (mapa['grosorBorde'] as num?)?.toDouble() ?? grosorBordePorDefecto,
      colorTextoHex:
          (mapa['colorTextoHex'] as String?) ?? colorTextoPorDefecto,
    ).normalizar();
  }

  factory EstiloSubtitulos.desdeJson(String? jsonStr) {
    if (jsonStr == null || jsonStr.isEmpty) return porDefecto;
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map) {
        return EstiloSubtitulos.desdeMapa(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return porDefecto;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EstiloSubtitulos &&
            (other.escala - escala).abs() < 0.005 &&
            other.posicionVertical == posicionVertical &&
            (other.opacidadFondo - opacidadFondo).abs() < 0.005 &&
            (other.grosorBorde - grosorBorde).abs() < 0.05 &&
            other.colorTextoHex == colorTextoHex);
  }

  @override
  int get hashCode => Object.hash(
        (escala * 100).round(),
        posicionVertical,
        (opacidadFondo * 100).round(),
        (grosorBorde * 10).round(),
        colorTextoHex,
      );
}
