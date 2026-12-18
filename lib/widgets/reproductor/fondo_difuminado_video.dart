import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../modelos/modelo_config_fondo_difuminado.dart';
import '../../modelos/modelo_opciones_reproduccion.dart';
import '../../servicios/logica_acople_zoom.dart';

/// Capa de fondo difuminado en tiempo real (Modo Ambiente) que rellena las
/// franjas negras laterales (horizontal) y superior/inferior (vertical).
///
/// Reutiliza el mismo `textureId` de hardware del [VideoController] activo sobre
/// un lienzo lógico reducido (~180 px) con `ImageFilter.blur` escalado por GPU
/// en un [RepaintBoundary] independiente para preservar 120/144 FPS sin doble
/// decodificación. Se acopla en vivo al nivel de zoom del video.
class FondoDifuminadoVideo extends StatelessWidget {
  final VideoController controlador;
  final ValueListenable<ConfigFondoDifuminado> configListenable;
  final ValueListenable<double> nivelZoomListenable;
  final Size tamanoViewport;
  final ModoRelacionAspecto aspecto;

  const FondoDifuminadoVideo({
    super.key,
    required this.controlador,
    required this.configListenable,
    required this.nivelZoomListenable,
    required this.tamanoViewport,
    required this.aspecto,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ConfigFondoDifuminado>(
      valueListenable: configListenable,
      builder: (context, config, _) {
        if (!config.activo) return const SizedBox.shrink();

        return ValueListenableBuilder<int?>(
          valueListenable: controlador.id,
          builder: (context, textureId, _) {
            if (textureId == null) return const SizedBox.shrink();

            return ValueListenableBuilder<Rect?>(
              valueListenable: controlador.rect,
              builder: (context, rect, _) {
                if (rect == null || rect.width <= 1.0 || rect.height <= 1.0) {
                  return const SizedBox.shrink();
                }

                final escalaRellenar =
                    LogicaAcopleZoom.calcularEscalaRellenarPantalla(
                      tamanoViewport: tamanoViewport,
                      tamanoVideo: Size(rect.width, rect.height),
                      aspecto: aspecto,
                    );

                final capaDesenfocada = RepaintBoundary(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ImageFiltered(
                        imageFilter: ImageFilter.blur(
                          sigmaX: config.sigmaBlur,
                          sigmaY: config.sigmaBlur,
                          tileMode: TileMode.clamp,
                        ),
                        child: FittedBox(
                          fit: BoxFit.cover,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: rect.width,
                            height: rect.height,
                            child: Texture(
                              textureId: textureId,
                              filterQuality: FilterQuality.low,
                            ),
                          ),
                        ),
                      ),
                      ColoredBox(
                        color: Colors.black.withValues(
                          alpha: config.opacidadScrim,
                        ),
                      ),
                    ],
                  ),
                );

                return ValueListenableBuilder<double>(
                  valueListenable: nivelZoomListenable,
                  child: capaDesenfocada,
                  builder: (context, escalaActual, child) {
                    final estado =
                        LogicaAcopleZoom.calcularEstadoFondoDifuminado(
                          escalaActual: escalaActual,
                          escalaRellenar: escalaRellenar,
                        );
                    if (estado.opacidad <= 0.004) {
                      return const SizedBox.shrink();
                    }

                    return IgnorePointer(
                      child: ClipRect(
                        child: Opacity(
                          opacity: estado.opacidad,
                          child: Transform.scale(
                            scale: estado.escala,
                            alignment: Alignment.center,
                            child: child,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}
