import 'dart:convert';

/// Configuración persistible del efecto **Glassmorphism** (vidrio esmerilado)
/// optimizado para mantener 60/120/144 Hz constantes sin lag.
///
/// Por defecto utiliza **cristal óptico fluido** (translucidez calibrada +
/// gradiente especular + borde luminoso, con **0 `BackdropFilter`**) para
/// eliminar por completo los cortes de render pass en GPU durante el scroll y
/// la reproducción de video. El desenfoque gaussiano real (`desenfoqueRealGpu`)
/// queda como opción explícita desactivada por defecto.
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

  /// Permite activar/desactivar el acabado de cristal específicamente en los
  /// botones, cápsulas y OSD del reproductor de video.
  final bool aplicarEnBotonesReproductor;

  /// Activa el desenfoque gaussiano real por GPU (`BackdropFilter`) en la barra
  /// inferior y mini-reproductor. Desactivado por defecto para garantizar
  /// fluidez total a 120/144 Hz sin caídas de FPS en GPUs móviles.
  final bool desenfoqueRealGpu;

  /// Intensidad del cristal, reflejo y borde (`0.15` a `1.0`).
  final double intensidad;

  const ConfigGlassmorphism({
    this.activo = true,
    this.aplicarEnBotonesReproductor = true,
    this.desenfoqueRealGpu = false,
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
      desenfoqueRealGpu: desenfoqueRealGpu,
      intensidad: valor,
    );
  }

  ConfigGlassmorphism copyWith({
    bool? activo,
    bool? aplicarEnBotonesReproductor,
    bool? desenfoqueRealGpu,
    double? intensidad,
  }) {
    return ConfigGlassmorphism(
      activo: activo ?? this.activo,
      aplicarEnBotonesReproductor:
          aplicarEnBotonesReproductor ?? this.aplicarEnBotonesReproductor,
      desenfoqueRealGpu: desenfoqueRealGpu ?? this.desenfoqueRealGpu,
      intensidad: intensidad ?? this.intensidad,
    ).normalizar();
  }

  /// Indica si el efecto visual debe aplicarse en una superficie concreta.
  bool activoPara({required bool esBotonReproductor}) {
    if (!activo) return false;
    if (esBotonReproductor && !aplicarEnBotonesReproductor) return false;
    return true;
  }

  /// Indica si esta superficie debe montar un `BackdropFilter` real en GPU.
  /// Nunca se monta sobre botones/OSD del reproductor de video.
  bool usaBlurRealPara({required bool esBotonReproductor}) {
    if (!activo || !desenfoqueRealGpu) return false;
    return !esBotonReproductor;
  }

  /// Porcentaje legible de intensidad (15% – 100%).
  int get porcentaje => (normalizar().intensidad * 100).round();

  /// Sigma de desenfoque gaussiano ultra-ligero (`2.9–8.0`) cuando el usuario
  /// activa explícitamente [desenfoqueRealGpu].
  double get sigmaBlur {
    final norm = normalizar().intensidad;
    return 2.0 + (norm * 6.0);
  }

  /// Opacidad del micro-borde luminoso que simula el canto del cristal.
  double get opacidadBorde {
    final norm = normalizar().intensidad;
    return 0.14 + (norm * 0.18);
  }

  /// Opacidad sugerida del tinte oscuro translúcido del cristal.
  double get factorTinteFondo {
    final norm = normalizar().intensidad;
    return 0.36 + (norm * 0.24);
  }

  /// Brillo diagonal sutil del cristal.
  double get opacidadReflejo {
    final norm = normalizar().intensidad;
    return 0.08 + (norm * 0.13);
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
      'desenfoqueRealGpu': norm.desenfoqueRealGpu,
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
        final desenfoqueReal = decoded['desenfoqueRealGpu'] is bool
            ? decoded['desenfoqueRealGpu'] as bool
            : false;
        final rawIntensidad = decoded['intensidad'];
        final intensidad = rawIntensidad is num
            ? rawIntensidad.toDouble()
            : intensidadPorDefecto;
        return ConfigGlassmorphism(
          activo: activo,
          aplicarEnBotonesReproductor: aplicarEnBotones,
          desenfoqueRealGpu: desenfoqueReal,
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
        other.desenfoqueRealGpu == desenfoqueRealGpu &&
        (other.intensidad - intensidad).abs() < 0.0005;
  }

  @override
  int get hashCode => Object.hash(
    activo,
    aplicarEnBotonesReproductor,
    desenfoqueRealGpu,
    (intensidad * 1000).round(),
  );
}
