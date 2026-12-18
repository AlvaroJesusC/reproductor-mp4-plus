import 'dart:ui';

import '../modelos/modelo_opciones_reproduccion.dart';

/// Tipo de acoplamiento automático al finalizar un gesto de zoom multitáctil.
enum TipoAcopleZoom {
  ninguno,
  ajusteOriginal,
  rellenarPantalla,
  reacomodarBordes,
}

/// Resultado inmutable del cálculo de acople al soltar un gesto de zoom.
class ResultadoAcopleZoom {
  final double escalaObjetivo;
  final Offset offsetObjetivo;
  final TipoAcopleZoom tipo;
  final bool debeAnimar;

  const ResultadoAcopleZoom({
    required this.escalaObjetivo,
    required this.offsetObjetivo,
    required this.tipo,
    required this.debeAnimar,
  });
}

/// Estado acoplado del fondo difuminado respecto al zoom actual del video.
class EstadoFondoDifuminadoZoom {
  final double opacidad;
  final double escala;

  const EstadoFondoDifuminadoZoom({
    required this.opacidad,
    required this.escala,
  });
}

/// Lógica pura para el acoplamiento suave del zoom (efecto elástico, encaje
/// magnético a 100% / rellenar pantalla y transición fluida del fondo difuminado).
class LogicaAcopleZoom {
  const LogicaAcopleZoom._();

  static const double escalaMinimaElastica = 0.86;
  static const double escalaMaxima = 5.0;
  static const double umbralSnapOriginal = 1.08;
  static const double margenSnapRellenar = 0.14;
  static const double escalaMaximaSnapRellenar = 2.45;

  /// Calcula el factor de escala necesario para cubrir por completo las franjas
  /// negras del viewport actual (de `contain` a `cover`).
  static double calcularEscalaRellenarPantalla({
    required Size tamanoViewport,
    required Size tamanoVideo,
    required ModoRelacionAspecto aspecto,
  }) {
    if (tamanoViewport.width <= 0 || tamanoViewport.height <= 0) {
      return 1.0;
    }
    if (aspecto == ModoRelacionAspecto.rellenar) {
      return 1.0;
    }

    final double arVideo = switch (aspecto) {
      ModoRelacionAspecto.dieciseisNueve => 16.0 / 9.0,
      ModoRelacionAspecto.cuatroTres => 4.0 / 3.0,
      ModoRelacionAspecto.ajustar || ModoRelacionAspecto.original =>
        (tamanoVideo.width > 0 && tamanoVideo.height > 0)
            ? (tamanoVideo.width / tamanoVideo.height)
            : (16.0 / 9.0),
      ModoRelacionAspecto.rellenar =>
        tamanoViewport.width / tamanoViewport.height,
    };

    if (arVideo <= 0 || arVideo.isNaN || arVideo.isInfinite) {
      return 1.0;
    }

    final arViewport = tamanoViewport.width / tamanoViewport.height;
    final ratio = arViewport >= arVideo
        ? (arViewport / arVideo)
        : (arVideo / arViewport);

    if (ratio.isNaN || ratio.isInfinite || ratio < 1.01) {
      return 1.0;
    }
    return ratio.clamp(1.0, 4.0).toDouble();
  }

  /// Aplica resistencia elástica suave cuando el usuario pellizca hacia adentro
  /// por debajo de `1.0x`, evitando un tope seco y permitiendo rebote fluido.
  static double aplicarResistenciaElastica(double escalaCruda) {
    if (escalaCruda.isNaN || escalaCruda.isInfinite) return 1.0;
    if (escalaCruda >= 1.0) {
      return escalaCruda.clamp(1.0, escalaMaxima).toDouble();
    }
    final exceso = (1.0 - escalaCruda).clamp(0.0, 1.0);
    return (1.0 - (exceso * 0.35))
        .clamp(escalaMinimaElastica, 1.0)
        .toDouble();
  }

  /// Acota el desplazamiento (pan) permitido para una escala y viewport dados.
  static Offset limitarOffset({
    required Offset offset,
    required double escala,
    required Size tamanoViewport,
  }) {
    if (escala <= 1.001) return Offset.zero;
    final maxPanX = ((escala - 1.0) * tamanoViewport.width / 2.0).clamp(
      0.0,
      double.infinity,
    );
    final maxPanY = ((escala - 1.0) * tamanoViewport.height / 2.0).clamp(
      0.0,
      double.infinity,
    );
    return Offset(
      offset.dx.clamp(-maxPanX, maxPanX).toDouble(),
      offset.dy.clamp(-maxPanY, maxPanY).toDouble(),
    );
  }

  /// Determina el objetivo de acople animado al soltar el gesto de zoom:
  /// - Cerca o por debajo de `1.0x` -> regresa suavemente a `100%` (Original).
  /// - Cerca del factor exacto que cubre las franjas -> encaja suavemente a pantalla.
  /// - Zoom libre -> reacomoda únicamente si el desplazamiento quedó fuera de borde.
  static ResultadoAcopleZoom calcularObjetivoAcopleAlSoltar({
    required double escalaActual,
    required Offset offsetActual,
    required double escalaRellenar,
    required Size tamanoViewport,
  }) {
    // 1. Vuelta suave a Ajuste Original (100%)
    if (escalaActual <= umbralSnapOriginal) {
      final yaEnOriginal =
          (escalaActual - 1.0).abs() < 0.005 && offsetActual.distance < 0.5;
      return ResultadoAcopleZoom(
        escalaObjetivo: 1.0,
        offsetObjetivo: Offset.zero,
        tipo: TipoAcopleZoom.ajusteOriginal,
        debeAnimar: !yaEnOriginal,
      );
    }

    // 2. Acople magnético suave a "Rellenar pantalla" si hay franjas visibles
    // y el usuario soltó cerca del borde exacto sin haberse desplazado lejos del centro.
    final puedeSnapRellenar =
        escalaRellenar > 1.08 && escalaRellenar <= escalaMaximaSnapRellenar;
    final distanciaCentroMax =
        (tamanoViewport.shortestSide * 0.22).clamp(42.0, 140.0);

    if (puedeSnapRellenar &&
        (escalaActual - escalaRellenar).abs() <= margenSnapRellenar &&
        offsetActual.distance <= distanciaCentroMax) {
      final yaAcoplado =
          (escalaActual - escalaRellenar).abs() < 0.005 &&
          offsetActual.distance < 0.5;
      return ResultadoAcopleZoom(
        escalaObjetivo: escalaRellenar,
        offsetObjetivo: Offset.zero,
        tipo: TipoAcopleZoom.rellenarPantalla,
        debeAnimar: !yaAcoplado,
      );
    }

    // 3. Zoom libre: asegurar que el offset esté dentro de los límites válidos.
    final escalaNormalizada = escalaActual.clamp(1.0, escalaMaxima).toDouble();
    final offsetClampeado = limitarOffset(
      offset: offsetActual,
      escala: escalaNormalizada,
      tamanoViewport: tamanoViewport,
    );
    final requiereAjuste =
        (escalaActual - escalaNormalizada).abs() > 0.005 ||
        (offsetActual - offsetClampeado).distance > 0.5;

    return ResultadoAcopleZoom(
      escalaObjetivo: escalaNormalizada,
      offsetObjetivo: offsetClampeado,
      tipo: requiereAjuste
          ? TipoAcopleZoom.reacomodarBordes
          : TipoAcopleZoom.ninguno,
      debeAnimar: requiereAjuste,
    );
  }

  /// Calcula la opacidad y escala acoplada del fondo difuminado según el zoom
  /// activo del video, logrando una transición progresiva al acercar o alejar.
  static EstadoFondoDifuminadoZoom calcularEstadoFondoDifuminado({
    required double escalaActual,
    required double escalaRellenar,
  }) {
    // Escala sutil sincronizada para que el desenfoque "respire" junto al pellizco.
    final deltaZoom = (escalaActual - 1.0).clamp(-0.15, 0.85);
    final escalaFondo = (1.05 + (deltaZoom * 0.14)).clamp(1.0, 1.20).toDouble();

    // Si el video ya llena toda la pantalla por defecto (sin franjas), solo revelar
    // suavemente el fondo difuminado si el usuario pellizca hacia abajo (< 1.0x).
    if (escalaRellenar <= 1.02) {
      if (escalaActual >= 0.998) {
        return EstadoFondoDifuminadoZoom(opacidad: 0.0, escala: escalaFondo);
      }
      final t = ((1.0 - escalaActual) / 0.08).clamp(0.0, 1.0);
      return EstadoFondoDifuminadoZoom(opacidad: t, escala: escalaFondo);
    }

    // Con franjas visibles: 100% opaco en zoom <= 1.0x y desvanecimiento progresivo
    // conforme el video se acerca y supera el punto exacto de cobertura total.
    final inicioDesvanecido = (escalaRellenar - ((escalaRellenar - 1.0) * 0.25))
        .clamp(1.02, escalaRellenar);
    final finDesvanecido = escalaRellenar + 0.05;

    if (escalaActual <= inicioDesvanecido) {
      return EstadoFondoDifuminadoZoom(opacidad: 1.0, escala: escalaFondo);
    }
    if (escalaActual >= finDesvanecido) {
      return EstadoFondoDifuminadoZoom(opacidad: 0.0, escala: escalaFondo);
    }
    final progreso =
        (escalaActual - inicioDesvanecido) /
        (finDesvanecido - inicioDesvanecido);
    final opacidad = (1.0 - progreso).clamp(0.0, 1.0).toDouble();
    return EstadoFondoDifuminadoZoom(opacidad: opacidad, escala: escalaFondo);
  }
}
