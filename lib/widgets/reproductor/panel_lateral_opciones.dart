import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constantes/colores_app.dart';
import '../../servicios/servicio_preferencias.dart';
import 'panel_acoplado_reproductor.dart';

/// Panel adaptativo de ajustes y opciones ultraligero a 60/120/144 FPS sin BackdropFilter.
///
/// - En horizontal: se acopla al lateral derecho (`256–310 px`) con arrastre hacia la derecha para cerrar.
/// - En vertical: se acopla como hoja compacta inferior para dejar despejado el video.
class PanelLateralOpciones extends StatelessWidget {
  final double velocidadActual;
  final double boostAudioActual;
  final bool modoNocheActivo;
  final bool esPantallaCompletaHorizontal;
  final bool zoomActivo;
  final VoidCallback? alRestablecerZoom;
  final VoidCallback? alActivarPipNativo;
  final VoidCallback alMostrarModalVelocidad;
  final ValueChanged<double>? alCambiarVelocidadRapida;
  final VoidCallback? alMostrarAmplificadorAudio;
  final ValueChanged<double>? alCambiarBoostRapido;
  final ValueChanged<bool>? alCambiarModoNoche;
  final VoidCallback? alMostrarSincronizacion;
  final VoidCallback? alMostrarInfoVideo;
  final VoidCallback alAlternarOrientacion;
  final VoidCallback? alLiberarOrientacion;
  final int cantidadCapitulos;
  final VoidCallback? alMostrarModalCapitulos;
  final VoidCallback? alSiguienteCapitulo;

  const PanelLateralOpciones({
    super.key,
    required this.velocidadActual,
    this.boostAudioActual = 1.0,
    this.modoNocheActivo = false,
    required this.esPantallaCompletaHorizontal,
    this.zoomActivo = false,
    this.alRestablecerZoom,
    this.alActivarPipNativo,
    required this.alMostrarModalVelocidad,
    this.alCambiarVelocidadRapida,
    this.alMostrarAmplificadorAudio,
    this.alCambiarBoostRapido,
    this.alCambiarModoNoche,
    this.alMostrarSincronizacion,
    this.alMostrarInfoVideo,
    required this.alAlternarOrientacion,
    this.alLiberarOrientacion,
    this.cantidadCapitulos = 0,
    this.alMostrarModalCapitulos,
    this.alSiguienteCapitulo,
  });

  /// Despliega el panel acoplado al borde derecho (horizontal) o inferior (vertical).
  static Future<void> mostrar(
    BuildContext context, {
    required double velocidadActual,
    double boostAudioActual = 1.0,
    bool modoNocheActivo = false,
    required bool esPantallaCompletaHorizontal,
    bool zoomActivo = false,
    VoidCallback? alRestablecerZoom,
    VoidCallback? alActivarPipNativo,
    required VoidCallback alMostrarModalVelocidad,
    ValueChanged<double>? alCambiarVelocidadRapida,
    VoidCallback? alMostrarAmplificadorAudio,
    ValueChanged<double>? alCambiarBoostRapido,
    ValueChanged<bool>? alCambiarModoNoche,
    VoidCallback? alMostrarSincronizacion,
    VoidCallback? alMostrarInfoVideo,
    required VoidCallback alAlternarOrientacion,
    VoidCallback? alLiberarOrientacion,
    int cantidadCapitulos = 0,
    VoidCallback? alMostrarModalCapitulos,
    VoidCallback? alSiguienteCapitulo,
  }) {
    return PanelAcopladoReproductor.mostrar<void>(
      context,
      barrierLabel: 'Cerrar opciones',
      // Barrera transparente para que el video siga viéndose al 100%
      barrierColor: Colors.transparent,
      builder: (_) => PanelLateralOpciones(
        velocidadActual: velocidadActual,
        boostAudioActual: boostAudioActual,
        modoNocheActivo: modoNocheActivo,
        esPantallaCompletaHorizontal: esPantallaCompletaHorizontal,
        zoomActivo: zoomActivo,
        alRestablecerZoom: alRestablecerZoom,
        alActivarPipNativo: alActivarPipNativo,
        alMostrarModalVelocidad: alMostrarModalVelocidad,
        alCambiarVelocidadRapida: alCambiarVelocidadRapida,
        alMostrarAmplificadorAudio: alMostrarAmplificadorAudio,
        alCambiarBoostRapido: alCambiarBoostRapido,
        alCambiarModoNoche: alCambiarModoNoche,
        alMostrarSincronizacion: alMostrarSincronizacion,
        alMostrarInfoVideo: alMostrarInfoVideo,
        alAlternarOrientacion: alAlternarOrientacion,
        alLiberarOrientacion: alLiberarOrientacion,
        cantidadCapitulos: cantidadCapitulos,
        alMostrarModalCapitulos: alMostrarModalCapitulos,
        alSiguienteCapitulo: alSiguienteCapitulo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final esHorizontal = PanelAcopladoReproductor.esHorizontal(context);

    return PanelAcopladoReproductor(
      factorAnchoHorizontal: 0.40,
      minAnchoHorizontal: 256.0,
      maxAnchoHorizontal: 310.0,
      factorAltoVertical: 0.60,
      minAltoVertical: 260.0,
      maxAltoVertical: 460.0,
      child: Column(
        mainAxisSize: esHorizontal ? MainAxisSize.max : MainAxisSize.min,
        children: [
          const EncabezadoPanelAcoplado(
            icono: Icons.tune_rounded,
            titulo: 'Ajustes',
          ),
          Divider(
            height: 1,
            thickness: 0.8,
            color: Colors.white.withValues(alpha: 0.10),
          ),
          if (esHorizontal)
            Expanded(
              child: _construirListaOpciones(context, shrinkWrap: false),
            )
          else
            Flexible(
              child: _construirListaOpciones(context, shrinkWrap: true),
            ),
        ],
      ),
    );
  }

  Widget _construirListaOpciones(
    BuildContext context, {
    required bool shrinkWrap,
  }) {
    final puedeMostrarEnLinea =
        alCambiarVelocidadRapida != null ||
        alCambiarBoostRapido != null ||
        alCambiarModoNoche != null;

    return ValueListenableBuilder<bool>(
      valueListenable: ServicioPreferencias.controlesEnLineaPanelNotifier,
      builder: (context, enLineaActivo, _) {
        final usarEnLinea = enLineaActivo && puedeMostrarEnLinea;

        return ListView(
          shrinkWrap: shrinkWrap,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          children: [
            if (usarEnLinea) ...[
              _SeccionControlesRapidosEnLinea(
                velocidadInicial: velocidadActual,
                boostInicial: boostAudioActual,
                modoNocheInicial: modoNocheActivo,
                alCambiarVelocidad: alCambiarVelocidadRapida,
                alCambiarBoost: alCambiarBoostRapido,
                alCambiarModoNoche: alCambiarModoNoche,
                alAbrirVelocidadCompleta: () {
                  unawaited(HapticFeedback.selectionClick());
                  Navigator.of(context).pop();
                  alMostrarModalVelocidad();
                },
                alAbrirAmplificadorCompleto: alMostrarAmplificadorAudio != null
                    ? () {
                        unawaited(HapticFeedback.selectionClick());
                        Navigator.of(context).pop();
                        alMostrarAmplificadorAudio?.call();
                      }
                    : null,
              ),
              const SizedBox(height: 6),
            ],
            if (zoomActivo && alRestablecerZoom != null)
              _ElementoOpcionPanel(
                icono: Icons.zoom_out_map_rounded,
                colorIcono: ColoresApp.acentoPrimario,
                titulo: 'Restablecer Zoom (100%)',
                alPresionar: () {
                  unawaited(HapticFeedback.selectionClick());
                  Navigator.of(context).pop();
                  alRestablecerZoom?.call();
                },
              ),
            if (!usarEnLinea) ...[
              _ElementoOpcionPanel(
                icono: Icons.speed_rounded,
                colorIcono: Colors.white,
                titulo: 'Velocidad',
                subtitulo: '${velocidadActual}x',
                alPresionar: () {
                  unawaited(HapticFeedback.selectionClick());
                  Navigator.of(context).pop();
                  alMostrarModalVelocidad();
                },
              ),
              if (alMostrarAmplificadorAudio != null)
                _ElementoOpcionPanel(
                  icono: Icons.graphic_eq_rounded,
                  colorIcono: boostAudioActual > 1.005 || modoNocheActivo
                      ? ColoresApp.acentoBoost
                      : Colors.white,
                  titulo: 'Amplificador / Audio',
                  subtitulo: modoNocheActivo
                      ? 'Noche'
                      : '${(boostAudioActual * 100).round().clamp(100, 200)}%',
                  colorSubtitulo: modoNocheActivo
                      ? ColoresApp.acentoAzul
                      : (boostAudioActual > 1.005
                            ? ColoresApp.acentoBoost
                            : null),
                  alPresionar: () {
                    unawaited(HapticFeedback.selectionClick());
                    Navigator.of(context).pop();
                    alMostrarAmplificadorAudio?.call();
                  },
                ),
            ],
            if (alMostrarModalCapitulos != null)
              _ElementoOpcionPanel(
                icono: Icons.bookmarks_rounded,
                colorIcono: cantidadCapitulos > 0
                    ? ColoresApp.acentoPrimario
                    : Colors.white60,
                titulo: 'Capítulos / Episodios',
                subtitulo: cantidadCapitulos > 0 ? '$cantidadCapitulos' : '0',
                alPresionar: () {
                  unawaited(HapticFeedback.selectionClick());
                  Navigator.of(context).pop();
                  alMostrarModalCapitulos?.call();
                },
              ),
            if (cantidadCapitulos > 0 && alSiguienteCapitulo != null)
              _ElementoOpcionPanel(
                icono: Icons.skip_next_rounded,
                colorIcono: ColoresApp.acentoAmbar,
                titulo: 'Siguiente capítulo',
                alPresionar: () {
                  unawaited(HapticFeedback.selectionClick());
                  Navigator.of(context).pop();
                  alSiguienteCapitulo?.call();
                },
              ),
            if (alMostrarSincronizacion != null)
              _ElementoOpcionPanel(
                icono: Icons.sync_rounded,
                colorIcono: ColoresApp.acentoAmbar,
                titulo: 'Sincronizar Audio / Subs',
                alPresionar: () {
                  unawaited(HapticFeedback.selectionClick());
                  Navigator.of(context).pop();
                  alMostrarSincronizacion?.call();
                },
              ),
            if (alMostrarInfoVideo != null)
              _ElementoOpcionPanel(
                icono: Icons.info_outline_rounded,
                colorIcono: Colors.white70,
                titulo: 'Información del Video',
                alPresionar: () {
                  unawaited(HapticFeedback.selectionClick());
                  Navigator.of(context).pop();
                  alMostrarInfoVideo?.call();
                },
              ),
            _ElementoOpcionPanel(
              icono: esPantallaCompletaHorizontal
                  ? Icons.screen_lock_portrait_rounded
                  : Icons.screen_lock_landscape_rounded,
              colorIcono: Colors.white,
              titulo: esPantallaCompletaHorizontal
                  ? 'Fijar en vertical'
                  : 'Fijar en horizontal',
              alPresionar: () {
                unawaited(HapticFeedback.selectionClick());
                Navigator.of(context).pop();
                alAlternarOrientacion();
              },
            ),
            if (alLiberarOrientacion != null)
              _ElementoOpcionPanel(
                icono: Icons.screen_rotation_rounded,
                colorIcono: Colors.white,
                titulo: 'Auto-rotación libre',
                alPresionar: () {
                  unawaited(HapticFeedback.selectionClick());
                  Navigator.of(context).pop();
                  alLiberarOrientacion?.call();
                },
              ),
            if (alActivarPipNativo != null)
              _ElementoOpcionPanel(
                icono: Icons.picture_in_picture_alt_rounded,
                colorIcono: ColoresApp.acentoAzul,
                titulo: 'Ventana flotante (PiP Android)',
                alPresionar: () {
                  unawaited(HapticFeedback.selectionClick());
                  Navigator.of(context).pop();
                  alActivarPipNativo?.call();
                },
              ),
          ],
        );
      },
    );
  }
}

/// Bloque compacto de controles rápidos en línea (velocidad, boost y Modo Noche)
/// que aplica cambios en tiempo real sin cerrar el panel lateral.
class _SeccionControlesRapidosEnLinea extends StatefulWidget {
  final double velocidadInicial;
  final double boostInicial;
  final bool modoNocheInicial;
  final ValueChanged<double>? alCambiarVelocidad;
  final ValueChanged<double>? alCambiarBoost;
  final ValueChanged<bool>? alCambiarModoNoche;
  final VoidCallback alAbrirVelocidadCompleta;
  final VoidCallback? alAbrirAmplificadorCompleto;

  const _SeccionControlesRapidosEnLinea({
    required this.velocidadInicial,
    required this.boostInicial,
    required this.modoNocheInicial,
    this.alCambiarVelocidad,
    this.alCambiarBoost,
    this.alCambiarModoNoche,
    required this.alAbrirVelocidadCompleta,
    this.alAbrirAmplificadorCompleto,
  });

  @override
  State<_SeccionControlesRapidosEnLinea> createState() =>
      _SeccionControlesRapidosEnLineaState();
}

class _SeccionControlesRapidosEnLineaState
    extends State<_SeccionControlesRapidosEnLinea> {
  static const List<double> _presetsVelocidad = <double>[
    0.75,
    1.0,
    1.25,
    1.5,
    2.0,
  ];
  static const List<double> _presetsBoost = <double>[1.0, 1.5, 2.0];

  late double _velocidad;
  late double _boost;
  late bool _modoNoche;

  @override
  void initState() {
    super.initState();
    _velocidad = widget.velocidadInicial;
    _boost = widget.boostInicial;
    _modoNoche = widget.modoNocheInicial;
  }

  String _etiquetaVelocidad(double v) {
    if (v == 1.0) return '1x';
    if (v == 2.0) return '2x';
    return '${v}x';
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
          width: 0.85,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(9, 8, 9, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.alCambiarVelocidad != null) ...[
              Row(
                children: [
                  const Icon(
                    Icons.speed_rounded,
                    color: Colors.white70,
                    size: 15,
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'Velocidad',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: widget.alAbrirVelocidadCompleta,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      child: Text(
                        '${_velocidad}x ▾',
                        style: const TextStyle(
                          color: ColoresApp.acentoPrimario,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (var i = 0; i < _presetsVelocidad.length; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      child: _ChipControlEnLinea(
                        etiqueta: _etiquetaVelocidad(_presetsVelocidad[i]),
                        activo: (_velocidad - _presetsVelocidad[i]).abs() < 0.02,
                        colorActivo: ColoresApp.acentoPrimario,
                        alPresionar: () {
                          final nueva = _presetsVelocidad[i];
                          unawaited(HapticFeedback.selectionClick());
                          setState(() => _velocidad = nueva);
                          widget.alCambiarVelocidad?.call(nueva);
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
            if (widget.alCambiarBoost != null ||
                widget.alCambiarModoNoche != null) ...[
              const SizedBox(height: 9),
              Row(
                children: [
                  Icon(
                    Icons.graphic_eq_rounded,
                    color: _boost > 1.005
                        ? ColoresApp.acentoBoost
                        : Colors.white70,
                    size: 15,
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'Audio rápido',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (widget.alAbrirAmplificadorCompleto != null)
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: widget.alAbrirAmplificadorCompleto,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        child: Text(
                          'Más ▾',
                          style: TextStyle(
                            color: ColoresApp.acentoBoost,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  if (widget.alCambiarBoost != null)
                    for (var i = 0; i < _presetsBoost.length; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        child: _ChipControlEnLinea(
                          etiqueta: '${(_presetsBoost[i] * 100).round()}%',
                          activo: (_boost - _presetsBoost[i]).abs() < 0.05,
                          colorActivo: _presetsBoost[i] > 1.0
                              ? ColoresApp.acentoBoost
                              : ColoresApp.acentoPrimario,
                          alPresionar: () {
                            final nuevo = _presetsBoost[i];
                            unawaited(HapticFeedback.selectionClick());
                            setState(() => _boost = nuevo);
                            widget.alCambiarBoost?.call(nuevo);
                          },
                        ),
                      ),
                    ],
                  if (widget.alCambiarModoNoche != null) ...[
                    if (widget.alCambiarBoost != null) const SizedBox(width: 4),
                    Expanded(
                      flex: 2,
                      child: _ChipControlEnLinea(
                        etiqueta: 'Noche',
                        icono: Icons.nightlight_round,
                        activo: _modoNoche,
                        colorActivo: ColoresApp.acentoAzul,
                        alPresionar: () {
                          final nuevo = !_modoNoche;
                          unawaited(HapticFeedback.selectionClick());
                          setState(() => _modoNoche = nuevo);
                          widget.alCambiarModoNoche?.call(nuevo);
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChipControlEnLinea extends StatelessWidget {
  final String etiqueta;
  final IconData? icono;
  final bool activo;
  final Color colorActivo;
  final VoidCallback alPresionar;

  const _ChipControlEnLinea({
    required this.etiqueta,
    this.icono,
    required this.activo,
    required this.colorActivo,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: activo,
      label: etiqueta,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: alPresionar,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: activo
                  ? colorActivo.withValues(alpha: 0.22)
                  : Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: activo
                    ? colorActivo.withValues(alpha: 0.72)
                    : Colors.white.withValues(alpha: 0.12),
                width: activo ? 1.1 : 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icono != null) ...[
                  Icon(
                    icono,
                    size: 11.5,
                    color: activo ? colorActivo : Colors.white70,
                  ),
                  const SizedBox(width: 3),
                ],
                Flexible(
                  child: Text(
                    etiqueta,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.clip,
                    style: TextStyle(
                      color: activo ? colorActivo : Colors.white70,
                      fontSize: 10.5,
                      fontWeight: activo ? FontWeight.w700 : FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ElementoOpcionPanel extends StatelessWidget {
  final IconData icono;
  final Color colorIcono;
  final String titulo;
  final String? subtitulo;
  final Color? colorSubtitulo;
  final VoidCallback alPresionar;

  const _ElementoOpcionPanel({
    required this.icono,
    required this.colorIcono,
    required this.titulo,
    this.subtitulo,
    this.colorSubtitulo,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: alPresionar,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  Icon(icono, color: colorIcono, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      titulo,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (subtitulo != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.15),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        subtitulo!,
                        style: TextStyle(
                          color: colorSubtitulo ?? ColoresApp.acentoPrimario,
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
