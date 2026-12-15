/// Modos de ajuste de relación de aspecto para la pantalla del reproductor.
enum ModoRelacionAspecto {
  ajustar('Ajustar a Pantalla (Fit)'),
  rellenar('Rellenar Pantalla (Crop/Fill)'),
  dieciseisNueve('16:9 Estándar'),
  cuatroTres('4:3 Clásico'),
  original('Tamaño Original 1:1');

  final String etiqueta;
  const ModoRelacionAspecto(this.etiqueta);
}

/// Estilo de presentación del HUD de controles dentro del reproductor.
enum EstiloControlesReproductor {
  /// HUD completo predeterminado con barras superior, central e inferior.
  estandar(
    clave: 'estandar',
    etiqueta: 'Estándar',
    descripcion: 'Controles completos arriba, al centro y abajo',
  ),

  /// HUD ultra-limpio: solo regresar, título, play/pausa y barra de tiempo fina.
  /// Todas las acciones secundarias se agrupan dentro del panel lateral.
  minimalista(
    clave: 'minimalista',
    etiqueta: 'Minimalista',
    descripcion: 'Solo título, Play/Pausa y barra fina; el resto en el panel lateral',
  ),

  /// HUD despejado con una cápsula vertical translúcida en el lateral derecho
  /// para accesos rápidos (subtítulos, bloqueo, pantalla completa y opciones).
  minimalistaLateral(
    clave: 'minimalista_lateral',
    etiqueta: 'Lateral',
    descripcion: 'Pantalla limpia con controles rápidos en una cápsula lateral',
  );

  final String clave;
  final String etiqueta;
  final String descripcion;

  const EstiloControlesReproductor({
    required this.clave,
    required this.etiqueta,
    required this.descripcion,
  });

  /// Indica si el HUD utiliza un diseño limpio/minimalista.
  bool get esMinimalista => this != EstiloControlesReproductor.estandar;

  /// Indica si el HUD muestra la cápsula vertical de accesos rápidos en el borde lateral.
  bool get usaRielLateral =>
      this == EstiloControlesReproductor.minimalistaLateral;

  /// Devuelve el siguiente estilo en orden cíclico (útil para alternar desde el panel).
  EstiloControlesReproductor get siguiente => switch (this) {
    EstiloControlesReproductor.estandar =>
      EstiloControlesReproductor.minimalista,
    EstiloControlesReproductor.minimalista =>
      EstiloControlesReproductor.minimalistaLateral,
    EstiloControlesReproductor.minimalistaLateral =>
      EstiloControlesReproductor.estandar,
  };

  /// Resuelve una clave persistida al valor correspondiente (por defecto `estandar`).
  static EstiloControlesReproductor desdeClave(String? clave) {
    for (final estilo in values) {
      if (estilo.clave == clave) return estilo;
    }
    return EstiloControlesReproductor.estandar;
  }
}

/// Estado de los gestos táctiles en pantalla (OSD).
enum TipoGestoOSD { ninguno, brillo, volumen, posicionTiempo, zoom, capitulo }

/// Estado reactivo exclusivo para el avance y scrubber de la barra de progreso.
class EstadoProgresoReproductor {
  final int posicionMs;
  final int duracionMs;
  final int bufferMs;

  const EstadoProgresoReproductor({
    this.posicionMs = 0,
    this.duracionMs = 0,
    this.bufferMs = 0,
  });

  EstadoProgresoReproductor copiarCon({
    int? posicionMs,
    int? duracionMs,
    int? bufferMs,
  }) {
    return EstadoProgresoReproductor(
      posicionMs: posicionMs ?? this.posicionMs,
      duracionMs: duracionMs ?? this.duracionMs,
      bufferMs: bufferMs ?? this.bufferMs,
    );
  }
}

/// Estado reactivo exclusivo para reproducción y buffering (play / pause / loader).
class EstadoReproduccionVideo {
  final bool reproduciendo;
  final bool cargando;

  const EstadoReproduccionVideo({
    this.reproduciendo = false,
    this.cargando = false,
  });

  EstadoReproduccionVideo copiarCon({bool? reproduciendo, bool? cargando}) {
    return EstadoReproduccionVideo(
      reproduciendo: reproduciendo ?? this.reproduciendo,
      cargando: cargando ?? this.cargando,
    );
  }
}

/// Estado reactivo de la reproducción para actualizar componentes de UI de forma aislada.
class EstadoInterfazReproductor {
  final bool reproduciendo;
  final bool cargando;
  final int posicionMs;
  final int duracionMs;
  final int bufferMs;

  const EstadoInterfazReproductor({
    this.reproduciendo = false,
    this.cargando = false,
    this.posicionMs = 0,
    this.duracionMs = 0,
    this.bufferMs = 0,
  });

  EstadoInterfazReproductor copiarCon({
    bool? reproduciendo,
    bool? cargando,
    int? posicionMs,
    int? duracionMs,
    int? bufferMs,
  }) {
    return EstadoInterfazReproductor(
      reproduciendo: reproduciendo ?? this.reproduciendo,
      cargando: cargando ?? this.cargando,
      posicionMs: posicionMs ?? this.posicionMs,
      duracionMs: duracionMs ?? this.duracionMs,
      bufferMs: bufferMs ?? this.bufferMs,
    );
  }
}
