import 'dart:convert';

/// Posición perimetral del botón flotante de desbloqueo cuando la pantalla
/// del reproductor está bloqueada.
///
/// Las 8 ubicaciones rodean el borde seguro del lienzo de video para no
/// obstruir la acción central en orientación vertical u horizontal.
enum PosicionBotonDesbloqueo {
  arribaIzquierda(
    clave: 'arriba_izquierda',
    etiqueta: 'Arriba izq.',
    etiquetaCorta: 'Arr. izq.',
    etiquetaLarga: 'Esquina superior izquierda',
  ),
  arribaCentro(
    clave: 'arriba_centro',
    etiqueta: 'Arriba centro',
    etiquetaCorta: 'Arriba',
    etiquetaLarga: 'Borde superior centrado',
  ),
  arribaDerecha(
    clave: 'arriba_derecha',
    etiqueta: 'Arriba der.',
    etiquetaCorta: 'Arr. der.',
    etiquetaLarga: 'Esquina superior derecha',
  ),
  centroIzquierda(
    clave: 'centro_izquierda',
    etiqueta: 'Centro izq.',
    etiquetaCorta: 'Izq.',
    etiquetaLarga: 'Borde lateral izquierdo',
  ),
  centroDerecha(
    clave: 'centro_derecha',
    etiqueta: 'Centro der.',
    etiquetaCorta: 'Der.',
    etiquetaLarga: 'Borde lateral derecho',
  ),
  abajoIzquierda(
    clave: 'abajo_izquierda',
    etiqueta: 'Abajo izq.',
    etiquetaCorta: 'Abj. izq.',
    etiquetaLarga: 'Esquina inferior izquierda',
  ),
  abajoCentro(
    clave: 'abajo_centro',
    etiqueta: 'Abajo centro',
    etiquetaCorta: 'Abajo',
    etiquetaLarga: 'Borde inferior centrado',
  ),
  abajoDerecha(
    clave: 'abajo_derecha',
    etiqueta: 'Abajo der.',
    etiquetaCorta: 'Abj. der.',
    etiquetaLarga: 'Esquina inferior derecha',
  );

  final String clave;
  final String etiqueta;
  final String etiquetaCorta;
  final String etiquetaLarga;

  const PosicionBotonDesbloqueo({
    required this.clave,
    required this.etiqueta,
    required this.etiquetaCorta,
    required this.etiquetaLarga,
  });

  static PosicionBotonDesbloqueo desdeClave(String? clave) {
    if (clave == null || clave.isEmpty) {
      return PosicionBotonDesbloqueo.abajoIzquierda;
    }
    for (final pos in values) {
      if (pos.clave == clave) return pos;
    }
    return PosicionBotonDesbloqueo.abajoIzquierda;
  }
}

/// Formato visual del botón Glassmorphism de desbloqueo.
enum EstiloBotonDesbloqueo {
  capsula(
    clave: 'capsula',
    etiqueta: 'Con texto',
    descripcion: 'Cristal con icono y etiqueta "Desbloquear"',
  ),
  compacto(
    clave: 'compacto',
    etiqueta: 'Solo icono',
    descripcion: 'Botón compacto de cristal solo con el candado',
  );

  final String clave;
  final String etiqueta;
  final String descripcion;

  const EstiloBotonDesbloqueo({
    required this.clave,
    required this.etiqueta,
    required this.descripcion,
  });

  bool get muestraTexto => this == EstiloBotonDesbloqueo.capsula;

  static EstiloBotonDesbloqueo desdeClave(String? clave) {
    if (clave == null || clave.isEmpty) {
      return EstiloBotonDesbloqueo.capsula;
    }
    for (final estilo in values) {
      if (estilo.clave == clave) return estilo;
    }
    return EstiloBotonDesbloqueo.capsula;
  }
}

/// Preset predefinido para configurar el botón de desbloqueo con un solo toque.
typedef PresetBotonDesbloqueo = ({
  String id,
  String etiqueta,
  String descripcion,
  ConfigBotonDesbloqueo config,
});

/// Configuración persistible e inmutable del botón flotante de desbloqueo en el
/// reproductor (posición perimetral, escala de tamaño y formato visual).
class ConfigBotonDesbloqueo {
  static const double escalaMin = 0.75;
  static const double escalaMax = 1.45;
  static const double escalaPaso = 0.05;
  static const double escalaPorDefecto = 1.00;

  static const ConfigBotonDesbloqueo porDefecto = ConfigBotonDesbloqueo();

  /// Presets rápidos de tamaño para ajustar la escala sin arrastrar el slider.
  static const List<({String etiqueta, double escala})> presetsTamano = [
    (etiqueta: 'Pequeño', escala: 0.80),
    (etiqueta: 'Normal', escala: 1.00),
    (etiqueta: 'Grande', escala: 1.20),
    (etiqueta: 'Extra', escala: 1.40),
  ];

  /// Ajustes predefinidos combinando posición, tamaño y estilo ergonómicos.
  static const List<PresetBotonDesbloqueo> presets = [
    (
      id: 'clasico',
      etiqueta: 'Clásico',
      descripcion: 'Abajo izq. · Normal · Con texto',
      config: ConfigBotonDesbloqueo(
        posicion: PosicionBotonDesbloqueo.abajoIzquierda,
        escala: 1.00,
        estilo: EstiloBotonDesbloqueo.capsula,
      ),
    ),
    (
      id: 'discreto',
      etiqueta: 'Discreto',
      descripcion: 'Arriba izq. · 85% · Solo icono',
      config: ConfigBotonDesbloqueo(
        posicion: PosicionBotonDesbloqueo.arribaIzquierda,
        escala: 0.85,
        estilo: EstiloBotonDesbloqueo.compacto,
      ),
    ),
    (
      id: 'pulgar_derecho',
      etiqueta: 'Pulgar der.',
      descripcion: 'Abajo der. · 115% · Con texto',
      config: ConfigBotonDesbloqueo(
        posicion: PosicionBotonDesbloqueo.abajoDerecha,
        escala: 1.15,
        estilo: EstiloBotonDesbloqueo.capsula,
      ),
    ),
    (
      id: 'lateral',
      etiqueta: 'Lateral',
      descripcion: 'Centro der. · 95% · Solo icono',
      config: ConfigBotonDesbloqueo(
        posicion: PosicionBotonDesbloqueo.centroDerecha,
        escala: 0.95,
        estilo: EstiloBotonDesbloqueo.compacto,
      ),
    ),
    (
      id: 'centrado',
      etiqueta: 'Centrado',
      descripcion: 'Abajo centro · 105% · Con texto',
      config: ConfigBotonDesbloqueo(
        posicion: PosicionBotonDesbloqueo.abajoCentro,
        escala: 1.05,
        estilo: EstiloBotonDesbloqueo.capsula,
      ),
    ),
  ];

  final PosicionBotonDesbloqueo posicion;
  final double escala;
  final EstiloBotonDesbloqueo estilo;

  const ConfigBotonDesbloqueo({
    this.posicion = PosicionBotonDesbloqueo.abajoIzquierda,
    this.escala = escalaPorDefecto,
    this.estilo = EstiloBotonDesbloqueo.capsula,
  });

  /// Porcentaje legible de tamaño (75% – 145%).
  int get porcentajeTamano => (normalizar().escala * 100).round();

  /// Etiqueta descriptiva del tamaño actual.
  String get etiquetaTamano {
    final norm = normalizar().escala;
    if (norm <= 0.88) return 'Pequeño';
    if (norm <= 1.10) return 'Normal';
    if (norm <= 1.30) return 'Grande';
    return 'Extra';
  }

  /// Resumen compacto para mostrar en la insignia de Ajustes.
  String get resumenCorto => '$porcentajeTamano%';

  /// Subtítulo descriptivo para la fila de Ajustes.
  String get resumenDetalle =>
      '${posicion.etiqueta} · $etiquetaTamano ($porcentajeTamano%) · ${estilo.etiqueta}';

  /// Devuelve el preset exacto si la configuración actual coincide con uno.
  PresetBotonDesbloqueo? get presetCoincidente {
    final norm = normalizar();
    for (final preset in presets) {
      if (preset.config == norm) return preset;
    }
    return null;
  }

  /// Normaliza valores fuera de rango o no finitos al paso de `0.05`.
  ConfigBotonDesbloqueo normalizar() {
    final crudo = (escala.isNaN || escala.isInfinite)
        ? escalaPorDefecto
        : escala;
    final redondeado = ((crudo / escalaPaso).round() * escalaPaso)
        .clamp(escalaMin, escalaMax)
        .toDouble();
    return ConfigBotonDesbloqueo(
      posicion: posicion,
      escala: redondeado,
      estilo: estilo,
    );
  }

  ConfigBotonDesbloqueo copiarCon({
    PosicionBotonDesbloqueo? posicion,
    double? escala,
    EstiloBotonDesbloqueo? estilo,
  }) {
    return ConfigBotonDesbloqueo(
      posicion: posicion ?? this.posicion,
      escala: escala ?? this.escala,
      estilo: estilo ?? this.estilo,
    ).normalizar();
  }

  String aJson() {
    final norm = normalizar();
    return jsonEncode(<String, Object>{
      'posicion': norm.posicion.clave,
      'escala': norm.escala,
      'estilo': norm.estilo.clave,
    });
  }

  factory ConfigBotonDesbloqueo.desdeJson(String? raw) {
    if (raw == null || raw.isEmpty) return porDefecto;
    try {
      final dec = jsonDecode(raw);
      if (dec is Map) {
        final rawEscala = dec['escala'];
        return ConfigBotonDesbloqueo(
          posicion: PosicionBotonDesbloqueo.desdeClave(
            dec['posicion']?.toString(),
          ),
          escala: rawEscala is num ? rawEscala.toDouble() : escalaPorDefecto,
          estilo: EstiloBotonDesbloqueo.desdeClave(dec['estilo']?.toString()),
        ).normalizar();
      }
    } catch (_) {}
    return porDefecto;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ConfigBotonDesbloqueo &&
        other.posicion == posicion &&
        other.estilo == estilo &&
        (other.escala - escala).abs() < 0.001;
  }

  @override
  int get hashCode => Object.hash(posicion, estilo, (escala * 100).round());
}
