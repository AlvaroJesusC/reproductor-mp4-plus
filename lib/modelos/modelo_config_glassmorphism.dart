import 'dart:convert';

/// Configuración persistible del efecto **Glassmorphism** (vidrio esmerilado)
/// aplicado únicamente en superficies flotantes clave y botones puntuales del
/// reproductor para preservar 120/144 FPS.
class ConfigGlassmorphism {
  static const double intensidadMin = 0.15;
  static const double intensidadMax = 1.0;
  static const double intensidadPorDefecto = 0.55;

  /// Presets rápidos para calibrar el nivel de cristal con un solo toque.
  static const List<({String etiqueta, double valor})> presets = [
    (etiqueta: 'Sutil', valor: 0.25),
    (etiqueta: 'Equilibrado', valor: 0.55),
    (etiqueta: 'Cristal', valor: 0.80),
    (etiqueta: 'Intenso', valor: 1.00),
  ];

  /// Interruptor maestro del efecto Glassmorphism en la aplicación.
  final bool activo;

  /// Permite activar/desactivar el desenfoque específicamente en los botones
  /// y cápsulas puntuales que flotan sobre la textura de video.
  final bool aplicarEnBotonesReproductor;

  /// Intensidad del desenfoque y reflejo del borde (`0.15` a `1.0`).
  final double intensidad;

  const ConfigGlassmorphism({
    this.activo = true,
    this.aplicarEnBotonesReproductor = true,
    this.intensidad = intensidadPorDefecto,
  });

  static const ConfigGlassmorphism porDefecto = ConfigGlassmorphism();

  /// Normaliza valores fuera de rango o no finitos para garantizar estabilidad GPU.
  ConfigGlassmorphism normalizar() {
    final valor = (intensidad.isNaN || intensidad.isInfinite)
        ? intensidadPorDefecto
        : intensidad.clamp(intensidadMin, intensidadMax).toDouble();
    return ConfigGlassmorphism(
      activo: activo,
      aplicarEnBotonesReproductor: aplicarEnBotonesReproductor,
      intensidad: valor,
    );
  }

  ConfigGlassmorphism copyWith({
    bool? activo,
    bool? aplicarEnBotonesReproductor,
    double? intensidad,
  }) {
    return ConfigGlassmorphism(
      activo: activo ?? this.activo,
      aplicarEnBotonesReproductor:
          aplicarEnBotonesReproductor ?? this.aplicarEnBotonesReproductor,
      intensidad: intensidad ?? this.intensidad,
    ).normalizar();
  }

  /// Indica si el efecto debe renderizarse para una superficie concreta.
  bool activoPara({required bool esBotonReproductor}) {
    if (!activo) return false;
    if (esBotonReproductor && !aplicarEnBotonesReproductor) return false;
    return true;
  }

  /// Porcentaje legible de intensidad (15% – 100%).
  int get porcentaje => (normalizar().intensidad * 100).round();

  /// Sigma de desenfoque gaussiano ligero acotado entre `3.7` y `10.5` para
  /// mantener fluidez constante en pantallas de 60/120/144 Hz sin caídas GPU.
  double get sigmaBlur {
    final norm = normalizar().intensidad;
    return 2.5 + (norm * 8.0);
  }

  /// Opacidad del micro-borde luminoso que simula el canto del cristal.
  double get opacidadBorde {
    final norm = normalizar().intensidad;
    return 0.14 + (norm * 0.16);
  }

  /// Opacidad sugerida del tinte oscuro translúcido del cristal.
  double get factorTinteFondo {
    final norm = normalizar().intensidad;
    return 0.36 + (norm * 0.22);
  }

  /// Brillo diagonal sutil del cristal.
  double get opacidadReflejo {
    final norm = normalizar().intensidad;
    return 0.08 + (norm * 0.12);
  }

  /// Etiqueta descriptiva según la intensidad actual.
  String get etiquetaNivel {
    final norm = normalizar().intensidad;
    if (norm < 0.38) return 'Sutil';
    if (norm < 0.68) return 'Equilibrado';
    if (norm < 0.90) return 'Cristal';
    return 'Intenso';
  }

  /// Resumen corto para insignias en Ajustes.
  String get resumenCorto => activo ? '$porcentaje%' : 'Off';

  String aJson() {
    final norm = normalizar();
    return jsonEncode({
      'activo': norm.activo,
      'aplicarEnBotonesReproductor': norm.aplicarEnBotonesReproductor,
      'intensidad': norm.intensidad,
    });
  }

  factory ConfigGlassmorphism.desdeJson(String? jsonStr) {
    if (jsonStr == null || jsonStr.isEmpty) {
      return ConfigGlassmorphism.porDefecto;
    }
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map<String, dynamic>) {
        final activo = decoded['activo'] is bool
            ? decoded['activo'] as bool
            : true;
        final aplicarEnBotones =
            decoded['aplicarEnBotonesReproductor'] is bool
            ? decoded['aplicarEnBotonesReproductor'] as bool
            : true;
        final rawIntensidad = decoded['intensidad'];
        final intensidad = rawIntensidad is num
            ? rawIntensidad.toDouble()
            : intensidadPorDefecto;
        return ConfigGlassmorphism(
          activo: activo,
          aplicarEnBotonesReproductor: aplicarEnBotones,
          intensidad: intensidad,
        ).normalizar();
      }
    } catch (_) {}
    return ConfigGlassmorphism.porDefecto;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ConfigGlassmorphism &&
        other.activo == activo &&
        other.aplicarEnBotonesReproductor == aplicarEnBotonesReproductor &&
        (other.intensidad - intensidad).abs() < 0.0005;
  }

  @override
  int get hashCode => Object.hash(
    activo,
    aplicarEnBotonesReproductor,
    (intensidad * 1000).round(),
  );
}
