import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constantes/colores_app.dart';
import 'panel_acoplado_reproductor.dart';

/// Panel adaptativo de ajustes y opciones ultraligero a 60/120/144 FPS sin BackdropFilter.
///
/// - En horizontal: se acopla al lateral derecho (`256–310 px`) con arrastre hacia la derecha para cerrar.
/// - En vertical: se acopla como hoja compacta inferior para dejar despejado el video.
class PanelLateralOpciones extends StatelessWidget {
  final double velocidadActual;
  final double boostAudioActual;
  final bool esPantallaCompletaHorizontal;
  final bool zoomActivo;
  final VoidCallback? alRestablecerZoom;
  final VoidCallback? alActivarPipNativo;
  final VoidCallback alMostrarModalVelocidad;
  final VoidCallback? alMostrarAmplificadorAudio;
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
    required this.esPantallaCompletaHorizontal,
    this.zoomActivo = false,
    this.alRestablecerZoom,
    this.alActivarPipNativo,
    required this.alMostrarModalVelocidad,
    this.alMostrarAmplificadorAudio,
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
    required bool esPantallaCompletaHorizontal,
    bool zoomActivo = false,
    VoidCallback? alRestablecerZoom,
    VoidCallback? alActivarPipNativo,
    required VoidCallback alMostrarModalVelocidad,
    VoidCallback? alMostrarAmplificadorAudio,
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
        esPantallaCompletaHorizontal: esPantallaCompletaHorizontal,
        zoomActivo: zoomActivo,
        alRestablecerZoom: alRestablecerZoom,
        alActivarPipNativo: alActivarPipNativo,
        alMostrarModalVelocidad: alMostrarModalVelocidad,
        alMostrarAmplificadorAudio: alMostrarAmplificadorAudio,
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
    return ListView(
      shrinkWrap: shrinkWrap,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      children: [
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
            colorIcono: boostAudioActual > 1.005
                ? ColoresApp.acentoBoost
                : Colors.white,
            titulo: 'Amplificador de Audio',
            subtitulo: '${(boostAudioActual * 100).round().clamp(100, 200)}%',
            colorSubtitulo: boostAudioActual > 1.005
                ? ColoresApp.acentoBoost
                : null,
            alPresionar: () {
              unawaited(HapticFeedback.selectionClick());
              Navigator.of(context).pop();
              alMostrarAmplificadorAudio?.call();
            },
          ),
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
