import 'dart:math' as math;

/// Resultado inmutable de aplicar un desplazamiento vertical en el gesto de volumen.
final class ResultadoGestoVolumen {
  /// Nivel de volumen del sistema operativo en `[0.0, 1.0]`.
  final double volumenSistema;

  /// Factor de amplificación por software (`libmpv`) en `[1.0, boostMaximo]`.
  final double boostAudio;

  /// Valor consolidado que muestra la cápsula OSD (`0.0..1.0` normal, `>1.0..2.0` boost).
  final double valorOsd;

  /// `true` en el instante exacto en que el gesto cruza de normal (`<=1.0`) a boost (`>1.0`).
  final bool entroEnBoost;

  /// `true` cuando el gesto llega justo a un extremo (`0%` o límite superior).
  final bool alcanzoLimite;

  const ResultadoGestoVolumen({
    required this.volumenSistema,
    required this.boostAudio,
    required this.valorOsd,
    required this.entroEnBoost,
    required this.alcanzoLimite,
  });
}

/// Lógica pura del amplificador de audio (Boost 100%–200%) para `libmpv`.
///
/// Separa la matemática de ganancia, dB y desambiguación del gesto de volumen
/// para mantener `PantallaReproductor` limpia y 100% verificable en pruebas.
abstract final class LogicaAmplificadorAudio {
  /// Factor normal sin amplificación (`100%`).
  static const double boostMinimo = 1.0;

  /// Factor máximo seguro de amplificación (`200%`, ~+18.1 dB en curva cúbica mpv).
  static const double boostMaximo = 2.0;

  /// Umbral a partir del cual se muestra aviso de precaución en altavoces pequeños.
  static const double umbralPrecaucion = 1.5;

  /// Presets rápidos expresados en porcentaje entero.
  static const List<int> presetsPorcentaje = <int>[100, 125, 150, 175, 200];

  /// Normaliza cualquier factor de boost al rango seguro `[boostMinimo, maxBoost]`.
  static double normalizarBoost(
    double valor, {
    double maxBoost = boostMaximo,
  }) {
    final limite = maxBoost.isNaN || maxBoost.isInfinite
        ? boostMaximo
        : maxBoost.clamp(boostMinimo, boostMaximo).toDouble();
    if (valor.isNaN || valor.isInfinite) return boostMinimo;
    final clamped = valor.clamp(boostMinimo, limite).toDouble();
    // Evitar residuos flotantes tipo 1.0001 que activen boost falsamente
    if (clamped < boostMinimo + 0.005) return boostMinimo;
    return clamped;
  }

  /// Convierte un factor de boost (`1.0..2.0`) al valor `volume` de `libmpv` (`100.0..200.0`).
  static double aVolumenMpv(double boost) {
    return (normalizarBoost(boost) * 100.0).roundToDouble();
  }

  /// Convierte el valor `volume` actual de `libmpv` a factor de boost en `[1.0, 2.0]`.
  static double desdeVolumenMpv(double volumenMpv) {
    if (volumenMpv.isNaN || volumenMpv.isInfinite || volumenMpv <= 100.0) {
      return boostMinimo;
    }
    return normalizarBoost(volumenMpv / 100.0);
  }

  /// Indica si el amplificador está activo por encima del 100% normal.
  static bool estaActivo(double boost) => normalizarBoost(boost) > boostMinimo;

  /// Calcula la ganancia aproximada en decibelios (dB) de la curva cúbica de `libmpv`:
  /// `gain = (volume / 100)^3` => `dB = 20 * log10(boost^3) = 60 * log10(boost)`.
  static double calcularGananciaDb(double boost) {
    final normalizado = normalizarBoost(boost);
    if (normalizado <= boostMinimo) return 0.0;
    return 60.0 * (math.log(normalizado) / math.ln10);
  }

  /// Formatea el porcentaje entero visible (`100%`..`200%`).
  static String formatearPorcentaje(double boost) {
    return '${(normalizarBoost(boost) * 100.0).round()}%';
  }

  /// Formatea la ganancia en decibelios (`0.0 dB` o `+10.6 dB`).
  static String formatearDb(double boost) {
    final db = calcularGananciaDb(boost);
    if (db <= 0.05) return '0.0 dB';
    return '+${db.toStringAsFixed(1)} dB';
  }

  /// Aplica un delta vertical continuo del gesto de volumen sobre el sistema y el boost.
  ///
  /// - Al subir: primero lleva el volumen del sistema hasta `1.0` (100%); si
  ///   [boostHabilitado] es `true`, el excedente eleva `boostAudio` hasta [maxBoost].
  /// - Al bajar: primero reduce `boostAudio` hasta `1.0` (100%); el excedente
  ///   reduce el volumen del sistema hasta `0.0`.
  /// - Si el usuario ya había activado boost manualmente desde el modal con el volumen
  ///   del sistema debajo de 100%, el gesto ajusta primero el boost sin saltos bruscos.
  static ResultadoGestoVolumen aplicarDeltaGestoVolumen({
    required double volumenSistema,
    required double boostActual,
    required double delta,
    required bool boostHabilitado,
    double maxBoost = boostMaximo,
  }) {
    final sisInicial = volumenSistema.isNaN || volumenSistema.isInfinite
        ? 0.5
        : volumenSistema.clamp(0.0, 1.0).toDouble();
    final limiteBoost = boostHabilitado
        ? maxBoost.clamp(boostMinimo, boostMaximo).toDouble()
        : boostMinimo;
    final boostInicial = normalizarBoost(
      boostActual,
      maxBoost: boostHabilitado ? limiteBoost : boostMaximo,
    );

    if (delta == 0.0 || delta.isNaN || delta.isInfinite) {
      return ResultadoGestoVolumen(
        volumenSistema: sisInicial,
        boostAudio: boostInicial,
        valorOsd: boostInicial > boostMinimo ? boostInicial : sisInicial,
        entroEnBoost: false,
        alcanzoLimite: false,
      );
    }

    var nuevoSistema = sisInicial;
    var nuevoBoost = boostInicial;

    if (delta > 0.0) {
      if (nuevoBoost > boostMinimo) {
        // Ya está en zona boost: seguir ajustando el boost con suavidad.
        nuevoBoost = normalizarBoost(
          nuevoBoost + delta,
          maxBoost: limiteBoost > boostMinimo ? limiteBoost : boostMaximo,
        );
      } else {
        final espacioSistema = 1.0 - nuevoSistema;
        if (delta <= espacioSistema) {
          nuevoSistema = (nuevoSistema + delta).clamp(0.0, 1.0).toDouble();
        } else {
          nuevoSistema = 1.0;
          final sobrante = delta - espacioSistema;
          if (boostHabilitado && limiteBoost > boostMinimo) {
            nuevoBoost = normalizarBoost(
              boostMinimo + sobrante,
              maxBoost: limiteBoost,
            );
          }
        }
      }
    } else {
      final bajada = -delta;
      if (nuevoBoost > boostMinimo) {
        final espacioBoost = nuevoBoost - boostMinimo;
        if (bajada < espacioBoost) {
          nuevoBoost = normalizarBoost(
            nuevoBoost - bajada,
            maxBoost: boostMaximo,
          );
        } else {
          nuevoBoost = boostMinimo;
          final sobrante = bajada - espacioBoost;
          nuevoSistema = (nuevoSistema - sobrante).clamp(0.0, 1.0).toDouble();
        }
      } else {
        nuevoSistema = (nuevoSistema - bajada).clamp(0.0, 1.0).toDouble();
      }
    }

    final valorOsd = nuevoBoost > boostMinimo ? nuevoBoost : nuevoSistema;
    final entroEnBoost =
        boostInicial <= boostMinimo && nuevoBoost > boostMinimo;

    final tocoCero = sisInicial > 0.0 && nuevoSistema == 0.0 && nuevoBoost == boostMinimo;
    final techoEfectivo = boostHabilitado ? limiteBoost : 1.0;
    final valorPrevio = boostInicial > boostMinimo ? boostInicial : sisInicial;
    final tocoTecho = valorPrevio < techoEfectivo && valorOsd >= techoEfectivo;

    return ResultadoGestoVolumen(
      volumenSistema: nuevoSistema,
      boostAudio: nuevoBoost,
      valorOsd: valorOsd,
      entroEnBoost: entroEnBoost,
      alcanzoLimite: tocoCero || tocoTecho,
    );
  }
}
