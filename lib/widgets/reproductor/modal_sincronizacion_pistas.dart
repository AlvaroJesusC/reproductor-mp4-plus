import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constantes/colores_app.dart';
import 'panel_acoplado_reproductor.dart';

/// Panel adaptativo y compacto para ajustar la sincronización (desfase) de audio y
/// subtítulos en tiempo real sin obstruir el centro ni la zona de subtítulos.
///
/// - En horizontal: se acopla al lateral derecho (`264–312 px`) con barrera
///   transparente para leer los subtítulos en la parte inferior central mientras se calibran.
/// - En vertical: se despliega como hoja compacta inferior bajo el video.
class ModalSincronizacionPistas extends StatefulWidget {
  final double desfaseSubtitulosSegundos;
  final double desfaseAudioSegundos;
  final ValueChanged<double> alCambiarDesfaseSubtitulos;
  final ValueChanged<double> alCambiarDesfaseAudio;

  const ModalSincronizacionPistas({
    super.key,
    required this.desfaseSubtitulosSegundos,
    required this.desfaseAudioSegundos,
    required this.alCambiarDesfaseSubtitulos,
    required this.alCambiarDesfaseAudio,
  });

  /// Muestra el panel de sincronización acoplado al lateral derecho o abajo.
  static Future<void> mostrar(
    BuildContext context, {
    required double desfaseSubtitulosSegundos,
    required double desfaseAudioSegundos,
    required ValueChanged<double> alCambiarDesfaseSubtitulos,
    required ValueChanged<double> alCambiarDesfaseAudio,
  }) {
    return PanelAcopladoReproductor.mostrar<void>(
      context,
      barrierLabel: 'Cerrar sincronización de pistas',
      // Barrera transparente para verificar video y subtítulos en vivo
      barrierColor: Colors.transparent,
      builder: (_) => ModalSincronizacionPistas(
        desfaseSubtitulosSegundos: desfaseSubtitulosSegundos,
        desfaseAudioSegundos: desfaseAudioSegundos,
        alCambiarDesfaseSubtitulos: alCambiarDesfaseSubtitulos,
        alCambiarDesfaseAudio: alCambiarDesfaseAudio,
      ),
    );
  }

  @override
  State<ModalSincronizacionPistas> createState() =>
      _ModalSincronizacionPistasState();
}

class _ModalSincronizacionPistasState extends State<ModalSincronizacionPistas> {
  late double _desfaseSubtitulos;
  late double _desfaseAudio;

  @override
  void initState() {
    super.initState();
    _desfaseSubtitulos = widget.desfaseSubtitulosSegundos;
    _desfaseAudio = widget.desfaseAudioSegundos;
  }

  void _ajustarSubtitulos(double delta) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      final nuevo = ((_desfaseSubtitulos + delta) * 10).round() / 10.0;
      _desfaseSubtitulos = nuevo.clamp(-10.0, 10.0);
      if (_desfaseSubtitulos.abs() < 0.05) _desfaseSubtitulos = 0.0;
    });
    widget.alCambiarDesfaseSubtitulos(_desfaseSubtitulos);
  }

  void _ajustarAudio(double delta) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      final nuevo = ((_desfaseAudio + delta) * 10).round() / 10.0;
      _desfaseAudio = nuevo.clamp(-5.0, 5.0);
      if (_desfaseAudio.abs() < 0.05) _desfaseAudio = 0.0;
    });
    widget.alCambiarDesfaseAudio(_desfaseAudio);
  }

  bool get _hayDesfaseGlobal =>
      _desfaseSubtitulos.abs() > 0.05 || _desfaseAudio.abs() > 0.05;

  void _restablecerTodo() {
    unawaited(HapticFeedback.mediumImpact());
    setState(() {
      _desfaseSubtitulos = 0.0;
      _desfaseAudio = 0.0;
    });
    widget.alCambiarDesfaseSubtitulos(0.0);
    widget.alCambiarDesfaseAudio(0.0);
  }

  @override
  Widget build(BuildContext context) {
    final esHorizontal = PanelAcopladoReproductor.esHorizontal(context);

    return PanelAcopladoReproductor(
      factorAnchoHorizontal: 0.36,
      minAnchoHorizontal: 264.0,
      maxAnchoHorizontal: 312.0,
      factorAltoVertical: 0.54,
      minAltoVertical: 220.0,
      maxAltoVertical: 380.0,
      child: Column(
        mainAxisSize: esHorizontal ? MainAxisSize.max : MainAxisSize.min,
        children: [
          EncabezadoPanelAcoplado(
            icono: Icons.sync_rounded,
            titulo: 'Sincronización de Pistas',
            accionExtra: _hayDesfaseGlobal
                ? InkWell(
                    onTap: _restablecerTodo,
                    borderRadius: BorderRadius.circular(7),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.refresh_rounded,
                            size: 13,
                            color: ColoresApp.acentoAmbar,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'Restablecer',
                            style: TextStyle(
                              color: ColoresApp.acentoAmbar,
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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TarjetaControlDesfase(
            icono: Icons.subtitles_rounded,
            titulo: 'Subtítulos',
            valorSegundos: _desfaseSubtitulos,
            alAjustar: _ajustarSubtitulos,
            alReiniciar: () => _ajustarSubtitulos(-_desfaseSubtitulos),
          ),
          const SizedBox(height: 10),
          _TarjetaControlDesfase(
            icono: Icons.audiotrack_rounded,
            titulo: 'Audio',
            valorSegundos: _desfaseAudio,
            alAjustar: _ajustarAudio,
            alReiniciar: () => _ajustarAudio(-_desfaseAudio),
          ),
        ],
      ),
    );
  }
}

class _TarjetaControlDesfase extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final double valorSegundos;
  final ValueChanged<double> alAjustar;
  final VoidCallback alReiniciar;

  const _TarjetaControlDesfase({
    required this.icono,
    required this.titulo,
    required this.valorSegundos,
    required this.alAjustar,
    required this.alReiniciar,
  });

  @override
  Widget build(BuildContext context) {
    final estaDesfasado = valorSegundos.abs() > 0.05;
    final valorStr = !estaDesfasado
        ? '0.0s'
        : '${valorSegundos > 0 ? "+" : ""}${valorSegundos.toStringAsFixed(1)}s';

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: estaDesfasado
              ? ColoresApp.acentoAmbar.withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.08),
          width: 1.0,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icono, size: 15, color: ColoresApp.textoSecundario),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ColoresApp.textoPrincipal,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (estaDesfasado) ...[
                InkWell(
                  onTap: () {
                    unawaited(HapticFeedback.lightImpact());
                    alReiniciar();
                  },
                  borderRadius: BorderRadius.circular(5),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.replay_rounded,
                          size: 11,
                          color: ColoresApp.acentoAmbar,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '0.0s',
                          style: TextStyle(
                            color: ColoresApp.acentoAmbar,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: estaDesfasado
                      ? ColoresApp.acentoAmbar.withValues(alpha: 0.16)
                      : ColoresApp.acentoVerde.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: estaDesfasado
                        ? ColoresApp.acentoAmbar.withValues(alpha: 0.38)
                        : ColoresApp.acentoVerde.withValues(alpha: 0.32),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!estaDesfasado) ...[
                      const Icon(
                        Icons.check_rounded,
                        size: 10,
                        color: ColoresApp.acentoVerde,
                      ),
                      const SizedBox(width: 3),
                    ],
                    Text(
                      valorStr,
                      style: TextStyle(
                        color: estaDesfasado
                            ? ColoresApp.acentoAmbar
                            : ColoresApp.acentoVerde,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              _BotonPasoDesfase(
                etiqueta: '-0.5s',
                alPresionar: () => alAjustar(-0.5),
              ),
              const SizedBox(width: 4),
              _BotonPasoDesfase(
                etiqueta: '-0.1s',
                alPresionar: () => alAjustar(-0.1),
              ),
              const SizedBox(width: 6),
              _BotonPasoDesfase(
                etiqueta: '+0.1s',
                alPresionar: () => alAjustar(0.1),
              ),
              const SizedBox(width: 4),
              _BotonPasoDesfase(
                etiqueta: '+0.5s',
                alPresionar: () => alAjustar(0.5),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BotonPasoDesfase extends StatelessWidget {
  final String etiqueta;
  final VoidCallback alPresionar;

  const _BotonPasoDesfase({required this.etiqueta, required this.alPresionar});

  @override
  Widget build(BuildContext context) {
    final esPositivo = etiqueta.startsWith('+');
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: alPresionar,
          borderRadius: BorderRadius.circular(7),
          child: Ink(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 0.8,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 38),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Text(
                    etiqueta,
                    style: TextStyle(
                      color: esPositivo
                          ? Colors.white
                          : ColoresApp.textoPrincipal,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.1,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
