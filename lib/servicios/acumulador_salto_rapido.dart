/// Acumulador puro para saltos rápidos consecutivos (+10s, +20s, +30s...)
/// estilo YouTube/VLC.
///
/// Evita que múltiples toques seguidos lean una posición obsoleta del motor
/// antes de que el seek anterior termine, manteniendo un destino optimista
/// en memoria durante la ventana activa de ráfaga y filtrando ticks obsoletos
/// de `stream.position` mientras `libmpv`/`MediaCodec` aterriza en el destino.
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

  /// Ventana máxima durante la cual se ignoran posiciones obsoletas del motor
  /// tras despachar un seek nativo mientras el decodificador hardware aterriza.
  final Duration ventanaConfirmacionMotor;

  /// Tiempo mínimo tras el despacho durante el cual la guarda permanece armada
  /// aunque el wrapper emita un eco optimista inmediato antes de un tick viejo
  /// de `libmpv`.
  final Duration duracionMinimaConfirmacion;

  /// Distancia máxima (en ms) entre la posición reportada por el motor y el
  /// destino buscado para considerar el seek confirmado.
  final int toleranciaConfirmacionMs;

  int? _ultimoDestinoMs;
  int _deltaAcumuladoSegundos = 0;
  DateTime? _ultimoToque;
  bool _seekPendienteDespacho = false;
  int? _destinoEnConfirmacionMs;
  DateTime? _instanteDespacho;

  AcumuladorSaltoRapido({
    this.ventanaAcumulacion = const Duration(milliseconds: 950),
    this.ventanaConfirmacionMotor = const Duration(milliseconds: 900),
    this.duracionMinimaConfirmacion = const Duration(milliseconds: 120),
    this.toleranciaConfirmacionMs = 2000,
  });

  /// Indica si hay un salto acumulado esperando a que venza el debounce de
  /// ráfaga antes de despacharse al motor nativo.
  bool get tieneSeekPendienteDespacho => _seekPendienteDespacho;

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

    final confirmacionPendiente = _destinoEnConfirmacionMs != null &&
        _instanteDespacho != null &&
        instante.difference(_instanteDespacho!) <= ventanaConfirmacionMotor;
    final motorAunAtrasado = confirmacionPendiente &&
        (posicionActualMotorMs - _destinoEnConfirmacionMs!).abs() >
            toleranciaConfirmacionMs;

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
      // Aunque la ráfaga del OSD haya caducado, si un seek reciente todavía no
      // aterriza en el motor, partir desde ese destino evita repetir el mismo frame.
      baseMs = motorAunAtrasado
          ? _destinoEnConfirmacionMs!
          : posicionActualMotorMs;
      _deltaAcumuladoSegundos = deltaSegundos;
    }

    final int destinoCrudo = baseMs + (deltaSegundos * 1000);
    final int destinoClampeado = duracionTotalMs > 0
        ? destinoCrudo.clamp(0, duracionTotalMs)
        : (destinoCrudo < 0 ? 0 : destinoCrudo);

    _ultimoDestinoMs = destinoClampeado;
    _ultimoToque = instante;
    _seekPendienteDespacho = true;

    return ResultadoSaltoRapido(
      destinoMs: destinoClampeado,
      deltaAcumuladoSegundos: _deltaAcumuladoSegundos,
    );
  }

  /// Marca que el seek hacia [destinoMs] fue enviado al motor nativo e inicia
  /// la ventana de confirmación para descartar ticks viejos de `stream.position`.
  void marcarSeekDespachado(int destinoMs, {DateTime? ahora}) {
    _seekPendienteDespacho = false;
    _destinoEnConfirmacionMs = destinoMs;
    _instanteDespacho = ahora ?? DateTime.now();
  }

  /// Devuelve `true` cuando un tick de `stream.position` proviene de antes del
  /// seek en curso y debe ignorarse para evitar rebotes del scrubber o lecturas
  /// obsoletas.
  bool debeIgnorarPosicionMotor(int posicionMotorMs, {DateTime? ahora}) {
    if (_seekPendienteDespacho) return true;

    final destino = _destinoEnConfirmacionMs;
    final instanteDespacho = _instanteDespacho;
    if (destino == null || instanteDespacho == null) return false;

    final instante = ahora ?? DateTime.now();
    final transcurrido = instante.difference(instanteDespacho);
    if (transcurrido > ventanaConfirmacionMotor) {
      _destinoEnConfirmacionMs = null;
      _instanteDespacho = null;
      return false;
    }

    final cercaDelDestino =
        (posicionMotorMs - destino).abs() <= toleranciaConfirmacionMs;
    if (cercaDelDestino) {
      // Mantener la guarda armada brevemente para absorber un posible tick viejo
      // emitido por libmpv justo después del eco optimista del wrapper Dart.
      if (transcurrido >= duracionMinimaConfirmacion) {
        _destinoEnConfirmacionMs = null;
        _instanteDespacho = null;
      }
      return false;
    }

    return true;
  }

  /// Devuelve la posición optimista vigente si hay un salto pendiente de
  /// despacho o esperando confirmación del motor; de lo contrario `null`.
  int? obtenerPosicionOptimistaActiva({DateTime? ahora}) {
    if (_seekPendienteDespacho && _ultimoDestinoMs != null) {
      return _ultimoDestinoMs;
    }
    final destino = _destinoEnConfirmacionMs;
    final instanteDespacho = _instanteDespacho;
    if (destino != null && instanteDespacho != null) {
      final instante = ahora ?? DateTime.now();
      if (instante.difference(instanteDespacho) <= ventanaConfirmacionMotor) {
        return destino;
      }
    }
    return null;
  }

  /// Indica si hay una ráfaga activa dentro de la ventana temporal.
  bool estaActivo({DateTime? ahora}) {
    if (_ultimoToque == null || _ultimoDestinoMs == null) return false;
    final instante = ahora ?? DateTime.now();
    return instante.difference(_ultimoToque!) <= ventanaAcumulacion;
  }

  /// Limpia la ráfaga acumulada y la confirmación pendiente (ej. al cambiar de
  /// video o iniciar arrastre manual del scrubber).
  void reiniciar() {
    _ultimoDestinoMs = null;
    _deltaAcumuladoSegundos = 0;
    _ultimoToque = null;
    _seekPendienteDespacho = false;
    _destinoEnConfirmacionMs = null;
    _instanteDespacho = null;
  }
}
