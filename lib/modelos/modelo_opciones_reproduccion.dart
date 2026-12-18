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

/// Tamaños seleccionables para el mini-reproductor flotante in-app.
/// Permite ajustar en vivo la altura de la tarjeta y el protagonismo del video.
enum TamanoMiniReproductor {
  compacto(
    clave: 'compacto',
    etiqueta: 'Compacto',
    etiquetaCorta: 'Compacto',
    descripcion: 'Tarjeta discreta de 68 px con vista previa compacta',
    alturaTarjeta: 68.0,
    proporcionMaxAnchoVideo: 0.42,
    maxLineasTitulo: 1,
    tamanoTitulo: 13.0,
    tamanoSubtitulo: 10.5,
    tamanoBotonPlay: 36.0,
    tamanoIconoPlay: 22.0,
    tamanoIconoCerrar: 18.0,
    paddingVertical: 5.0,
    usaLayoutDosFilasEnEstrecho: false,
  ),
  mediano(
    clave: 'mediano',
    etiqueta: 'Mediano',
    etiquetaCorta: 'Mediano',
    descripcion: 'Equilibrado de 84 px con video 16:9 más amplio y claro',
    alturaTarjeta: 84.0,
    proporcionMaxAnchoVideo: 0.46,
    maxLineasTitulo: 2,
    tamanoTitulo: 13.5,
    tamanoSubtitulo: 11.0,
    tamanoBotonPlay: 38.0,
    tamanoIconoPlay: 24.0,
    tamanoIconoCerrar: 19.0,
    paddingVertical: 5.0,
    usaLayoutDosFilasEnEstrecho: false,
  ),
  grande(
    clave: 'grande',
    etiqueta: 'Grande',
    etiquetaCorta: 'Grande',
    descripcion: 'Tarjeta de 98 px con video protagonista y controles cómodos',
    alturaTarjeta: 98.0,
    proporcionMaxAnchoVideo: 0.52,
    maxLineasTitulo: 2,
    tamanoTitulo: 13.5,
    tamanoSubtitulo: 11.0,
    tamanoBotonPlay: 40.0,
    tamanoIconoPlay: 24.0,
    tamanoIconoCerrar: 19.0,
    paddingVertical: 6.0,
    usaLayoutDosFilasEnEstrecho: true,
  ),
  extraGrande(
    clave: 'extra_grande',
    etiqueta: 'Extra grande',
    etiquetaCorta: 'XL',
    descripcion: 'Máxima visibilidad de 112 px para ver el video minimizado',
    alturaTarjeta: 112.0,
    proporcionMaxAnchoVideo: 0.56,
    maxLineasTitulo: 2,
    tamanoTitulo: 14.0,
    tamanoSubtitulo: 11.5,
    tamanoBotonPlay: 42.0,
    tamanoIconoPlay: 25.0,
    tamanoIconoCerrar: 20.0,
    paddingVertical: 6.0,
    usaLayoutDosFilasEnEstrecho: true,
  );

  final String clave;
  final String etiqueta;
  final String etiquetaCorta;
  final String descripcion;
  final double alturaTarjeta;
  final double proporcionMaxAnchoVideo;
  final int maxLineasTitulo;
  final double tamanoTitulo;
  final double tamanoSubtitulo;
  final double tamanoBotonPlay;
  final double tamanoIconoPlay;
  final double tamanoIconoCerrar;
  final double paddingVertical;
  final bool usaLayoutDosFilasEnEstrecho;

  const TamanoMiniReproductor({
    required this.clave,
    required this.etiqueta,
    required this.etiquetaCorta,
    required this.descripcion,
    required this.alturaTarjeta,
    required this.proporcionMaxAnchoVideo,
    required this.maxLineasTitulo,
    required this.tamanoTitulo,
    required this.tamanoSubtitulo,
    required this.tamanoBotonPlay,
    required this.tamanoIconoPlay,
    required this.tamanoIconoCerrar,
    required this.paddingVertical,
    required this.usaLayoutDosFilasEnEstrecho,
  });

  /// Valor predeterminado equilibrado para una mejor visualización del video minimizado.
  static const TamanoMiniReproductor porDefecto = TamanoMiniReproductor.mediano;

  /// Calcula el ancho ideal 16:9 del lienzo de video acotado al espacio disponible.
  double calcularAnchoVideo(double anchoTarjetaDisponible) {
    if (anchoTarjetaDisponible <= 0) return 84.0;
    final alturaVideo = (alturaTarjeta - (paddingVertical * 2) - 2.4).clamp(
      40.0,
      double.infinity,
    );
    final anchoIdeal16x9 = alturaVideo * (16.0 / 9.0);
    final techoProporcional = anchoTarjetaDisponible * proporcionMaxAnchoVideo;
    final techoSeguro = (anchoTarjetaDisponible - 128.0).clamp(
      64.0,
      anchoTarjetaDisponible,
    );
    final limiteMaximo = techoProporcional < techoSeguro
        ? techoProporcional
        : techoSeguro;
    final minimoSeguro = limiteMaximo < 64.0 ? limiteMaximo : 64.0;
    return anchoIdeal16x9.clamp(minimoSeguro, limiteMaximo).toDouble();
  }

  /// Resuelve una clave persistida al tamaño correspondiente (por defecto `mediano`).
  static TamanoMiniReproductor desdeClave(String? clave) {
    for (final tamano in values) {
      if (tamano.clave == clave) return tamano;
    }
    return porDefecto;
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
