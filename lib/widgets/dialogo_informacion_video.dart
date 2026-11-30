import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constantes/colores_app.dart';
import '../modelos/modelo_video.dart';
import 'reproductor/panel_acoplado_reproductor.dart';

/// Panel adaptativo con estilo cinemático OLED que muestra la ficha técnica
/// completa del video acoplada al borde lateral (horizontal) o inferior (vertical).
class DialogoInformacionVideo extends StatelessWidget {
  final ModeloVideo video;
  final int? ancho;
  final int? alto;
  final double? fps;
  final bool usarOpacidadConfigurable;

  const DialogoInformacionVideo({
    super.key,
    required this.video,
    this.ancho,
    this.alto,
    this.fps,
    this.usarOpacidadConfigurable = true,
  });

  /// Muestra la ficha técnica acoplada al lateral derecho (horizontal) o abajo (vertical).
  static Future<void> mostrar(
    BuildContext context,
    ModeloVideo video, {
    int? ancho,
    int? alto,
    double? fps,
    bool usarOpacidadConfigurable = true,
  }) {
    return PanelAcopladoReproductor.mostrar<void>(
      context,
      barrierLabel: 'Cerrar información del video',
      barrierColor: Colors.black.withValues(alpha: 0.22),
      builder: (_) => DialogoInformacionVideo(
        video: video,
        ancho: ancho,
        alto: alto,
        fps: fps,
        usarOpacidadConfigurable: usarOpacidadConfigurable,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final esHorizontal = PanelAcopladoReproductor.esHorizontal(context);
    final formatoFecha = DateFormat('dd/MM/yyyy • HH:mm');
    final fechaStr = formatoFecha.format(video.fechaModificacion);

    final String textoCalidad;
    if (ancho != null && alto != null && ancho! > 0 && alto! > 0) {
      if (fps != null && fps! > 0) {
        final fpsNum = fps! % 1 == 0
            ? fps!.toInt().toString()
            : fps!.toStringAsFixed(fps! >= 100 ? 0 : 2);
        textoCalidad = '$ancho × $alto • $fpsNum fps';
      } else {
        textoCalidad = '$ancho × $alto';
      }
    } else if (fps != null && fps! > 0) {
      final fpsNum = fps! % 1 == 0
          ? fps!.toInt().toString()
          : fps!.toStringAsFixed(fps! >= 100 ? 0 : 2);
      textoCalidad = '$fpsNum fps';
    } else {
      textoCalidad = 'No disponible';
    }

    final formatoStr = video.extension.isNotEmpty
        ? video.extension.toUpperCase()
        : 'VIDEO';
    final duracionStr = video.duracionTotalMs > 0
        ? video.duracionTotalLegible
        : 'Desconocida';
    final tamanoStr =
        '${video.tamanoLegible} (${NumberFormat('#,###').format(video.tamanoBytes)} B)';

    return PanelAcopladoReproductor(
      factorAnchoHorizontal: 0.38,
      minAnchoHorizontal: 276.0,
      maxAnchoHorizontal: 340.0,
      factorAltoVertical: 0.62,
      minAltoVertical: 260.0,
      maxAltoVertical: 460.0,
      colorFondo: usarOpacidadConfigurable ? null : ColoresApp.fondoSecundario,
      child: Column(
        mainAxisSize: esHorizontal ? MainAxisSize.max : MainAxisSize.min,
        children: [
          const EncabezadoPanelAcoplado(
            icono: Icons.info_outline_rounded,
            titulo: 'Información del Video',
          ),
          Divider(
            height: 1,
            thickness: 0.8,
            color: Colors.white.withValues(alpha: 0.10),
          ),
          if (esHorizontal)
            Expanded(
              child: _construirDetalles(
                textoCalidad: textoCalidad,
                formatoStr: formatoStr,
                duracionStr: duracionStr,
                tamanoStr: tamanoStr,
                fechaStr: fechaStr,
              ),
            )
          else
            Flexible(
              child: _construirDetalles(
                textoCalidad: textoCalidad,
                formatoStr: formatoStr,
                duracionStr: duracionStr,
                tamanoStr: tamanoStr,
                fechaStr: fechaStr,
              ),
            ),
        ],
      ),
    );
  }

  Widget _construirDetalles({
    required String textoCalidad,
    required String formatoStr,
    required String duracionStr,
    required String tamanoStr,
    required String fechaStr,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FilaDetalleVideo(etiqueta: 'Nombre', valor: video.nombre, maxLines: 2),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Divider(
                color: Colors.white.withValues(alpha: 0.08),
                height: 1,
              ),
            ),
            _FilaDetalleVideo(etiqueta: 'Calidad', valor: textoCalidad),
            const SizedBox(height: 8),
            _FilaDetalleVideo(etiqueta: 'Duración', valor: duracionStr),
            const SizedBox(height: 8),
            _FilaDetalleVideo(etiqueta: 'Tamaño', valor: tamanoStr),
            const SizedBox(height: 8),
            _FilaDetalleVideo(etiqueta: 'Formato', valor: formatoStr),
            const SizedBox(height: 8),
            _FilaDetalleVideo(
              etiqueta: 'Carpeta',
              valor: video.carpetaContenedora,
            ),
            const SizedBox(height: 8),
            _FilaDetalleVideo(etiqueta: 'Modificado', valor: fechaStr),
          ],
        ),
      ),
    );
  }
}

class _FilaDetalleVideo extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final int maxLines;

  const _FilaDetalleVideo({
    required this.etiqueta,
    required this.valor,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(
            '$etiqueta:',
            style: const TextStyle(
              color: ColoresApp.textoSecundario,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            valor,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: ColoresApp.textoPrincipal,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
