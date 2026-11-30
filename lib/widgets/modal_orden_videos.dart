import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constantes/colores_app.dart';
import '../modelos/modelo_orden_videos.dart';
import 'reproductor/panel_acoplado_reproductor.dart';

/// Panel adaptativo reutilizable con estética cinemática oscura para elegir el
/// criterio de ordenación predeterminado de los videos.
///
/// - En horizontal: se acopla al lateral (izquierdo desde la playlist o derecho por defecto).
/// - En vertical: se acopla como hoja compacta inferior.
final class ModalOrdenVideos extends StatelessWidget {
  final CriterioOrdenVideos criterioActual;
  final String titulo;
  final String subtitulo;
  final LadoAnclajeHorizontal ladoHorizontal;
  final bool usarOpacidadConfigurable;

  const ModalOrdenVideos({
    super.key,
    required this.criterioActual,
    this.titulo = 'Ordenar videos',
    this.subtitulo = 'Se aplicará por defecto en tus listas y reproducción',
    this.ladoHorizontal = LadoAnclajeHorizontal.derecho,
    this.usarOpacidadConfigurable = false,
  });

  /// Muestra el panel de ordenación y devuelve el [CriterioOrdenVideos] seleccionado,
  /// o `null` si el usuario lo cerró sin elegir.
  static Future<CriterioOrdenVideos?> mostrar(
    BuildContext context, {
    required CriterioOrdenVideos criterioActual,
    String titulo = 'Ordenar videos',
    String subtitulo = 'Se aplicará por defecto en tus listas y reproducción',
    bool usarNavegadorRaiz = false,
    LadoAnclajeHorizontal ladoHorizontal = LadoAnclajeHorizontal.derecho,
  }) {
    return PanelAcopladoReproductor.mostrar<CriterioOrdenVideos>(
      context,
      barrierLabel: 'Cerrar ordenación de videos',
      barrierColor: Colors.black.withValues(alpha: 0.24),
      ladoHorizontal: ladoHorizontal,
      usarNavegadorRaiz: usarNavegadorRaiz,
      builder: (ctx) => ModalOrdenVideos(
        criterioActual: criterioActual,
        titulo: titulo,
        subtitulo: subtitulo,
        ladoHorizontal: ladoHorizontal,
        usarOpacidadConfigurable: usarNavegadorRaiz,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final esHorizontal = PanelAcopladoReproductor.esHorizontal(context);

    return PanelAcopladoReproductor(
      ladoHorizontal: ladoHorizontal,
      factorAnchoHorizontal: 0.38,
      minAnchoHorizontal: 272.0,
      maxAnchoHorizontal: 340.0,
      factorAltoVertical: 0.68,
      minAltoVertical: 280.0,
      maxAltoVertical: 500.0,
      colorFondo: usarOpacidadConfigurable ? null : ColoresApp.fondoSecundario,
      child: Column(
        mainAxisSize: esHorizontal ? MainAxisSize.max : MainAxisSize.min,
        children: [
          EncabezadoPanelAcoplado(
            icono: Icons.sort_rounded,
            titulo: titulo,
            subtitulo: subtitulo,
          ),
          Divider(
            height: 1,
            thickness: 0.8,
            color: Colors.white.withValues(alpha: 0.10),
          ),
          if (esHorizontal)
            Expanded(child: _construirListaCriterios(context))
          else
            Flexible(child: _construirListaCriterios(context)),
        ],
      ),
    );
  }

  Widget _construirListaCriterios(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final criterio in CriterioOrdenVideos.values)
            _OpcionCriterioOrden(
              criterio: criterio,
              seleccionado: criterio == criterioActual,
              alSeleccionar: () {
                unawaited(HapticFeedback.selectionClick());
                Navigator.of(context).pop(criterio);
              },
            ),
        ],
      ),
    );
  }
}

final class _OpcionCriterioOrden extends StatelessWidget {
  final CriterioOrdenVideos criterio;
  final bool seleccionado;
  final VoidCallback alSeleccionar;

  const _OpcionCriterioOrden({
    required this.criterio,
    required this.seleccionado,
    required this.alSeleccionar,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Material(
        color: seleccionado
            ? ColoresApp.acentoPrimario.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: alSeleccionar,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: seleccionado
                    ? ColoresApp.acentoPrimario.withValues(alpha: 0.50)
                    : Colors.white.withValues(alpha: 0.06),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  criterio.icono,
                  size: 19,
                  color: seleccionado
                      ? ColoresApp.acentoPrimario
                      : ColoresApp.textoSecundario,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        criterio.etiqueta,
                        style: TextStyle(
                          color: seleccionado
                              ? ColoresApp.acentoPrimario
                              : ColoresApp.textoPrincipal,
                          fontSize: 13.5,
                          fontWeight: seleccionado
                              ? FontWeight.bold
                              : FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        criterio.descripcion,
                        style: const TextStyle(
                          color: ColoresApp.textoSecundario,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (seleccionado)
                  const Icon(
                    Icons.check_rounded,
                    color: ColoresApp.acentoPrimario,
                    size: 19,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
