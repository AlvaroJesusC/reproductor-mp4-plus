import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constantes/colores_app.dart';
import '../../servicios/logica_amplificador_audio.dart';
import 'panel_acoplado_reproductor.dart';

/// Panel adaptativo y ligero para calibrar el amplificador de audio (`100%–200%`)
/// en tiempo real sin obstruir el centro del video.
///
/// - En horizontal: se acopla al lateral derecho (`264–316 px`) con barrera transparente.
/// - En vertical: se despliega como hoja compacta inferior bajo el video.
class ModalAmplificadorAudio extends StatefulWidget {
  /// Factor actual de amplificación en `[1.0, 2.0]`.
  final double boostActual;

  /// Indica si el gesto vertical de volumen permite subir por encima de `100%`.
  final bool boostEnGestoHabilitado;

  /// Indica si el filtro de normalización dinámica (Modo Noche) está activo.
  final bool modoNocheActivo;

  /// Callback en vivo cuando cambia el factor de amplificación (`1.0..2.0`).
  final ValueChanged<double> alCambiarBoost;

  /// Callback cuando cambia la preferencia de permitir Boost desde el gesto.
  final ValueChanged<bool> alCambiarBoostEnGesto;

  /// Callback opcional para alternar Modo Noche (`dynaudnorm`) en vivo.
  final ValueChanged<bool>? alCambiarModoNoche;

  const ModalAmplificadorAudio({
    super.key,
    required this.boostActual,
    required this.boostEnGestoHabilitado,
    this.modoNocheActivo = false,
    required this.alCambiarBoost,
    required this.alCambiarBoostEnGesto,
    this.alCambiarModoNoche,
  });

  /// Muestra el panel del amplificador acoplado a la derecha o abajo.
  static Future<void> mostrar(
    BuildContext context, {
    required double boostActual,
    required bool boostEnGestoHabilitado,
    bool modoNocheActivo = false,
    required ValueChanged<double> alCambiarBoost,
    required ValueChanged<bool> alCambiarBoostEnGesto,
    ValueChanged<bool>? alCambiarModoNoche,
  }) {
    return PanelAcopladoReproductor.mostrar<void>(
      context,
      barrierLabel: 'Cerrar amplificador de audio',
      barrierColor: Colors.transparent,
      builder: (_) => ModalAmplificadorAudio(
        boostActual: boostActual,
        boostEnGestoHabilitado: boostEnGestoHabilitado,
        modoNocheActivo: modoNocheActivo,
        alCambiarBoost: alCambiarBoost,
        alCambiarBoostEnGesto: alCambiarBoostEnGesto,
        alCambiarModoNoche: alCambiarModoNoche,
      ),
    );
  }

  @override
  State<ModalAmplificadorAudio> createState() => _ModalAmplificadorAudioState();
}

class _ModalAmplificadorAudioState extends State<ModalAmplificadorAudio> {
  late double _boost;
  late bool _boostEnGesto;
  late bool _modoNoche;

  @override
  void initState() {
    super.initState();
    _boost = LogicaAmplificadorAudio.normalizarBoost(widget.boostActual);
    _boostEnGesto = widget.boostEnGestoHabilitado;
    _modoNoche = widget.modoNocheActivo;
  }

  bool get _estaAmplificado => LogicaAmplificadorAudio.estaActivo(_boost);

  bool get _esNivelAlto =>
      _boost > LogicaAmplificadorAudio.umbralPrecaucion + 0.005;

  void _aplicarBoost(double nuevoBoost, {bool conHaptico = true}) {
    final normalizado = LogicaAmplificadorAudio.normalizarBoost(nuevoBoost);
    if ((normalizado - _boost).abs() < 0.005) return;
    if (conHaptico) {
      unawaited(HapticFeedback.selectionClick());
    }
    setState(() {
      _boost = normalizado;
    });
    widget.alCambiarBoost(normalizado);
  }

  void _restablecer() {
    unawaited(HapticFeedback.mediumImpact());
    setState(() {
      _boost = LogicaAmplificadorAudio.boostMinimo;
    });
    widget.alCambiarBoost(LogicaAmplificadorAudio.boostMinimo);
  }

  void _alternarBoostEnGesto(bool valor) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _boostEnGesto = valor;
    });
    widget.alCambiarBoostEnGesto(valor);
  }

  void _alternarModoNoche(bool valor) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _modoNoche = valor;
    });
    widget.alCambiarModoNoche?.call(valor);
  }

  @override
  Widget build(BuildContext context) {
    final esHorizontal = PanelAcopladoReproductor.esHorizontal(context);

    return PanelAcopladoReproductor(
      factorAnchoHorizontal: 0.37,
      minAnchoHorizontal: 268.0,
      maxAnchoHorizontal: 316.0,
      factorAltoVertical: 0.56,
      minAltoVertical: 250.0,
      maxAltoVertical: 420.0,
      child: Column(
        mainAxisSize: esHorizontal ? MainAxisSize.max : MainAxisSize.min,
        children: [
          EncabezadoPanelAcoplado(
            icono: Icons.graphic_eq_rounded,
            titulo: 'Amplificador de Audio',
            accionExtra: _estaAmplificado
                ? InkWell(
                    onTap: _restablecer,
                    borderRadius: BorderRadius.circular(7),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.refresh_rounded,
                            size: 13,
                            color: ColoresApp.acentoBoost,
                          ),
                          SizedBox(width: 3),
                          Text(
                            'Normal',
                            style: TextStyle(
                              color: ColoresApp.acentoBoost,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : null,
          ),
          Divider(
            height: 1,
            thickness: 0.8,
            color: Colors.white.withValues(alpha: 0.10),
          ),
          if (esHorizontal)
            Expanded(child: _construirCuerpo())
          else
            Flexible(child: _construirCuerpo()),
        ],
      ),
    );
  }

  Widget _construirCuerpo() {
    final porcentaje = (_boost * 100.0).round().clamp(100, 200);
    final colorEstado = _estaAmplificado
        ? ColoresApp.acentoBoost
        : Colors.white;
    final textoEstado = _esNivelAlto
        ? 'Boost alto'
        : _estaAmplificado
        ? 'Boost activo'
        : 'Normal';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Tarjeta principal de calibración de ganancia
          Container(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.28),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _estaAmplificado
                    ? ColoresApp.acentoBoost.withValues(alpha: 0.35)
                    : Colors.white.withValues(alpha: 0.10),
                width: 0.9,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$porcentaje%',
                            style: TextStyle(
                              color: colorEstado,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              height: 1.05,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            LogicaAmplificadorAudio.formatearDb(_boost),
                            style: TextStyle(
                              color: _estaAmplificado
                                  ? ColoresApp.acentoBoost.withValues(
                                      alpha: 0.85,
                                    )
                                  : Colors.white60,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _estaAmplificado
                            ? ColoresApp.acentoBoost.withValues(alpha: 0.16)
                            : Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _estaAmplificado
                              ? ColoresApp.acentoBoost.withValues(alpha: 0.40)
                              : Colors.white.withValues(alpha: 0.14),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _estaAmplificado
                                ? Icons.graphic_eq_rounded
                                : Icons.volume_up_rounded,
                            size: 13,
                            color: _estaAmplificado
                                ? ColoresApp.acentoBoost
                                : Colors.white70,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            textoEstado,
                            style: TextStyle(
                              color: _estaAmplificado
                                  ? ColoresApp.acentoBoost
                                  : Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 34,
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: _estaAmplificado
                          ? ColoresApp.acentoBoost
                          : ColoresApp.acentoPrimario,
                      inactiveTrackColor: Colors.white.withValues(alpha: 0.16),
                      thumbColor: _estaAmplificado
                          ? ColoresApp.acentoBoost
                          : Colors.white,
                      overlayColor: ColoresApp.acentoBoost.withValues(
                        alpha: 0.18,
                      ),
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 15,
                      ),
                    ),
                    child: Slider(
                      value: porcentaje.toDouble(),
                      min: 100.0,
                      max: 200.0,
                      divisions: 20,
                      label: '$porcentaje%',
                      onChanged: (valorPct) {
                        _aplicarBoost(valorPct / 100.0, conHaptico: false);
                      },
                      onChangeEnd: (_) {
                        unawaited(HapticFeedback.selectionClick());
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                // Presets rápidos de amplificación en una sola fila compacta
                Row(
                  children: [
                    for (
                      var i = 0;
                      i < LogicaAmplificadorAudio.presetsPorcentaje.length;
                      i++
                    ) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        child: _construirChipPreset(
                          presetPct:
                              LogicaAmplificadorAudio.presetsPorcentaje[i],
                          seleccionado:
                              porcentaje ==
                              LogicaAmplificadorAudio.presetsPorcentaje[i],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Interruptor para permitir Boost directamente con el gesto vertical de volumen
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _alternarBoostEnGesto(!_boostEnGesto),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.10),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.swipe_vertical_rounded,
                      color: Colors.white70,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Boost en gesto de volumen',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            'Sigue deslizando arriba de 100%',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: _boostEnGesto,
                      activeThumbColor: ColoresApp.acentoBoost,
                      activeTrackColor: ColoresApp.acentoBoost.withValues(
                        alpha: 0.35,
                      ),
                      onChanged: _alternarBoostEnGesto,
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (widget.alCambiarModoNoche != null) ...[
            const SizedBox(height: 8),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _alternarModoNoche(!_modoNoche),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _modoNoche
                        ? ColoresApp.acentoAzul.withValues(alpha: 0.14)
                        : Colors.black.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _modoNoche
                          ? ColoresApp.acentoAzul.withValues(alpha: 0.40)
                          : Colors.white.withValues(alpha: 0.10),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.nightlight_round,
                        color: _modoNoche
                            ? ColoresApp.acentoAzul
                            : Colors.white70,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Modo Noche (diálogos claros)',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: 1),
                            Text(
                              'Nivela explosiones y realza voces bajas',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: _modoNoche,
                        activeThumbColor: ColoresApp.acentoAzul,
                        activeTrackColor: ColoresApp.acentoAzul.withValues(
                          alpha: 0.35,
                        ),
                        onChanged: _alternarModoNoche,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],

          if (_esNivelAlto) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: ColoresApp.acentoBoost.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: ColoresApp.acentoBoost.withValues(alpha: 0.28),
                  width: 0.8,
                ),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: ColoresApp.acentoBoost,
                    size: 15,
                  ),
                  SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Niveles mayores a 150% pueden distorsionar en altavoces pequeños.',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10.5,
                        height: 1.25,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirChipPreset({
    required int presetPct,
    required bool seleccionado,
  }) {
    final esPresetBoost = presetPct > 100;
    final colorActivo = esPresetBoost
        ? ColoresApp.acentoBoost
        : ColoresApp.acentoPrimario;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _aplicarBoost(presetPct / 100.0),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: seleccionado
                ? colorActivo.withValues(alpha: 0.22)
                : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: seleccionado
                  ? colorActivo.withValues(alpha: 0.70)
                  : Colors.white.withValues(alpha: 0.12),
              width: seleccionado ? 1.1 : 0.8,
            ),
          ),
          child: Text(
            '$presetPct%',
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              color: seleccionado ? colorActivo : Colors.white70,
              fontSize: 10.5,
              fontWeight: seleccionado ? FontWeight.bold : FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
