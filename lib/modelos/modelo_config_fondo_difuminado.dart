import 'dart:convert';

/// Configuración persistible del fondo difuminado (Modo Ambiente) que rellena
/// las franjas negras laterales (horizontal) y superior/inferior (vertical)
/// usando la propia textura de video desenfocada por GPU.
class ConfigFondoDifuminado {
  static const double intensidadMin = 0.15;
  static const double intensidadMax = 1.0;
  static const double intensidadPorDefecto = 0.55;

  /// Presets rápidos para calibrar el nivel de desenfoque con un toque.
  static const List<({String etiqueta, double valor})> presets = [
    (etiqueta: 'Suave', valor: 0.25),
    (etiqueta: 'Equilibrado', valor: 0.55),
    (etiqueta: 'Intenso', valor: 0.80),
    (etiqueta: 'Cinema', valor: 1.00),
  ];

  final bool activo;
  final double intensidad;

  const ConfigFondoDifuminado({
    this.activo = true,
    this.intensidad = intensidadPorDefecto,
  });

  static const ConfigFondoDifuminado porDefecto = ConfigFondoDifuminado();

  /// Normaliza valores fuera de rango o no finitos para garantizar estabilidad visual.
  ConfigFondoDifuminado normalizar() {
    final valor = (intensidad.isNaN || intensidad.isInfinite)
        ? intensidadPorDefecto
        : intensidad.clamp(intensidadMin, intensidadMax).toDouble();
    return ConfigFondoDifuminado(activo: activo, intensidad: valor);
  }

  ConfigFondoDifuminado copyWith({bool? activo, double? intensidad}) {
    return ConfigFondoDifuminado(
      activo: activo ?? this.activo,
      intensidad: intensidad ?? this.intensidad,
    ).normalizar();
  }

  /// Porcentaje legible de intensidad (15% – 100%).
  int get porcentaje => (normalizar().intensidad * 100).round();

  /// Sigma de desenfoque en píxeles lógicos de pantalla (constante entre vertical
  /// y horizontal) para un difuminado cremoso sin penalizar 120/144 FPS.
  double get sigmaBlur {
    final norm = normalizar().intensidad;
    return 4.0 + (norm * 22.0);
  }

  /// Oscurecimiento sutil sobre el desenfoque para preservar contraste del video y HUD.
  double get opacidadScrim {
    final norm = normalizar().intensidad;
    return 0.30 + (norm * 0.12);
  }

  /// Etiqueta descriptiva según el nivel actual.
  String get etiquetaNivel {
    final norm = normalizar().intensidad;
    if (norm < 0.38) return 'Suave';
    if (norm < 0.68) return 'Equilibrado';
    if (norm < 0.90) return 'Intenso';
    return 'Cinema';
  }

  /// Resumen corto para insignias en Ajustes.
  String get resumenCorto => activo ? '$porcentaje%' : 'Off';

  String aJson() {
    final norm = normalizar();
    return jsonEncode({'activo': norm.activo, 'intensidad': norm.intensidad});
  }

  factory ConfigFondoDifuminado.desdeJson(String? jsonStr) {
    if (jsonStr == null || jsonStr.isEmpty) {
      return ConfigFondoDifuminado.porDefecto;
    }
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map<String, dynamic>) {
        final activo = decoded['activo'] is bool
            ? decoded['activo'] as bool
            : true;
        final rawIntensidad = decoded['intensidad'];
        final intensidad = rawIntensidad is num
            ? rawIntensidad.toDouble()
            : intensidadPorDefecto;
        return ConfigFondoDifuminado(
          activo: activo,
          intensidad: intensidad,
        ).normalizar();
      }
    } catch (_) {}
    return ConfigFondoDifuminado.porDefecto;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ConfigFondoDifuminado &&
        other.activo == activo &&
        (other.intensidad - intensidad).abs() < 0.0005;
  }

  @override
  int get hashCode => Object.hash(activo, (intensidad * 1000).round());
}
