/// Acumulador puro para saltos rápidos consecutivos (+10s, +20s, +30s...)
/// estilo YouTube/VLC.
///
/// Evita que múltiples toques seguidos lean una posición obsoleta del motor
/// antes de que el seek anterior termine, manteniendo un destino optimista
/// en memoria durante la ventana activa de ráfaga.
class ResultadoSaltoRapido {
  /// Destino absoluto en milisegundos acotado a `[0, duracionMs]`.
  final int destinoMs;

  /// Delta acumulado en segundos para mostrar en el OSD (ej. `+20` o `-30`).
  final int deltaAcumuladoSegundos;

  const ResultadoSaltoRapido({
    required this.destinoMs,
    required this.deltaAcumuladoSegundos,
  });
}

class AcumuladorSaltoRapido {
  /// Ventana máxima entre toques consecutivos para seguir acumulando el salto.
  final Duration ventanaAcumulacion;

  int? _ultimoDestinoMs;
  int _deltaAcumuladoSegundos = 0;
  DateTime? _ultimoToque;

  AcumuladorSaltoRapido({
    this.ventanaAcumulacion = const Duration(milliseconds: 850),
  });

  /// Registra un nuevo salto relativo (`+10` o `-10`) y devuelve el destino
  /// optimista inmediato junto con el delta acumulado para el OSD.
  ResultadoSaltoRapido registrarSalto({
    required int deltaSegundos,
    required int posicionActualMotorMs,
    required int duracionTotalMs,
    DateTime? ahora,
  }) {
    final instante = ahora ?? DateTime.now();
    final dentroDeVentana = _ultimoToque != null &&
        _ultimoDestinoMs != null &&
        instante.difference(_ultimoToque!) <= ventanaAcumulacion;

    final cambioDeDireccion = dentroDeVentana &&
        ((_deltaAcumuladoSegundos > 0 && deltaSegundos < 0) ||
            (_deltaAcumuladoSegundos < 0 && deltaSegundos > 0));

    final int baseMs;
    if (dentroDeVentana && !cambioDeDireccion) {
      baseMs = _ultimoDestinoMs!;
      _deltaAcumuladoSegundos += deltaSegundos;
    } else if (dentroDeVentana && cambioDeDireccion) {
      // Si el usuario invierte dirección dentro de la ráfaga, partir del último
      // destino optimista para no perder el avance reciente, pero reiniciar OSD.
      baseMs = _ultimoDestinoMs!;
      _deltaAcumuladoSegundos = deltaSegundos;
    } else {
      baseMs = posicionActualMotorMs;
      _deltaAcumuladoSegundos = deltaSegundos;
    }

    final int destinoCrudo = baseMs + (deltaSegundos * 1000);
    final int destinoClampeado = duracionTotalMs > 0
        ? destinoCrudo.clamp(0, duracionTotalMs)
        : (destinoCrudo < 0 ? 0 : destinoCrudo);

    _ultimoDestinoMs = destinoClampeado;
    _ultimoToque = instante;

    return ResultadoSaltoRapido(
      destinoMs: destinoClampeado,
      deltaAcumuladoSegundos: _deltaAcumuladoSegundos,
    );
  }

  /// Indica si hay una ráfaga activa dentro de la ventana temporal.
  bool estaActivo({DateTime? ahora}) {
    if (_ultimoToque == null || _ultimoDestinoMs == null) return false;
    final instante = ahora ?? DateTime.now();
    return instante.difference(_ultimoToque!) <= ventanaAcumulacion;
  }

  /// Limpia la ráfaga acumulada (ej. al cambiar de video o iniciar scrubber).
  void reiniciar() {
    _ultimoDestinoMs = null;
    _deltaAcumuladoSegundos = 0;
    _ultimoToque = null;
  }
}
