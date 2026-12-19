import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../constantes/colores_app.dart';
import '../../modelos/modelo_opciones_reproduccion.dart';
import '../../servicios/servicio_preferencias.dart';
import '../../widgets/superficie_glass.dart';
import 'gestor_pip_global.dart';

/// Mini-reproductor flotante in-app tipo YouTube para reproductormp4.
/// Muestra video nativo 16:9 ampliable según el tamaño elegido en Ajustes,
/// título, botones de control ergonómicos y barra de progreso inferior a 144 FPS
/// con aislamiento en RepaintBoundary y cero interferencia con la navegación.
class MiniReproductorFlotante extends StatelessWidget {
  /// Permite forzar un tamaño específico en pruebas o vistas previas.
  final TamanoMiniReproductor? tamanoOverride;

  const MiniReproductorFlotante({super.key, this.tamanoOverride});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final gestor = GestorPipGlobal.instancia;
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);

    Widget construirTarjeta(TamanoMiniReproductor tamano) {
      return RepaintBoundary(
        child: AnimatedContainer(
          duration: sinAnimacion
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: tamano.alturaTarjeta,
          child: SuperficieGlass(
            borderRadius: BorderRadius.circular(14),
            colorTinte: ColoresApp.fondoTarjeta,
            multiplicadorTinte: 1.25,
            aislarRepintado: false,
            colorRespaldo: ColoresApp.fondoTarjeta,
            bordeRespaldo: Border.all(
              color: Colors.white.withValues(alpha: 0.13),
              width: 1.0,
            ),
            sombras: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.50),
                blurRadius: 16,
                spreadRadius: 1,
                offset: const Offset(0, 5),
              ),
            ],
            child: Material(
              color: Colors.transparent,
              child: Stack(
                children: [
                  // Cuerpo interactivo de la tarjeta flotante
                  Positioned.fill(
                    child: InkWell(
                      onTap: () => gestor.expandir(context),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final anchoVideo = tamano.calcularAnchoVideo(
                            constraints.maxWidth,
                          );
                          final anchoRestante =
                              constraints.maxWidth - anchoVideo - 24;
                          final usarDosFilas =
                              (tamano.usaLayoutDosFilasEnEstrecho &&
                                  constraints.maxWidth < 430) ||
                              (tamano != TamanoMiniReproductor.compacto &&
                                  anchoRestante < 165);

                          return Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                              6,
                              tamano.paddingVertical,
                              8,
                              tamano.paddingVertical + 2.4,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // 1. LIENZO DE VIDEO EN VIVO 16:9 AMPLIADO
                                _LienzoVideoMiniReproductor(
                                  controlador: gestor.controladorVideo,
                                  ancho: anchoVideo,
                                ),
                                const SizedBox(width: 10),

                                // 2. TÍTULO Y CONTROLES ADAPTADOS AL TAMAÑO
                                if (usarDosFilas)
                                  Expanded(
                                    child: _ContenidoDosFilasMiniReproductor(
                                      gestor: gestor,
                                      tamano: tamano,
                                    ),
                                  )
                                else
                                  Expanded(
                                    child: _ContenidoUnaFilaMiniReproductor(
                                      gestor: gestor,
                                      tamano: tamano,
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  // 3. BARRA DE PROGRESO INFERIOR ULTRA-DELGADA ESTILO YOUTUBE
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: ValueListenableBuilder<double>(
                      valueListenable: gestor.ratioProgreso,
                      builder: (context, ratio, _) {
                        return LinearProgressIndicator(
                          value: ratio,
                          minHeight: 2.4,
                          backgroundColor: Colors.white.withValues(alpha: 0.09),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            ColoresApp.acentoPrimario,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (tamanoOverride != null) {
      return construirTarjeta(tamanoOverride!);
    }

    return ValueListenableBuilder<TamanoMiniReproductor>(
      valueListenable: ServicioPreferencias.tamanoMiniReproductorNotifier,
      builder: (context, tamano, _) => construirTarjeta(tamano),
    );
  }
}

class _LienzoVideoMiniReproductor extends StatelessWidget {
  final VideoController? controlador;
  final double ancho;

  const _LienzoVideoMiniReproductor({
    required this.controlador,
    required this.ancho,
  });

  @override
  Widget build(BuildContext context) {
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);
    return AnimatedContainer(
      duration: sinAnimacion
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: ancho,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: controlador != null
          ? RepaintBoundary(
              child: Video(
                controller: controlador!,
                fit: BoxFit.cover,
                controls: NoVideoControls,
              ),
            )
          : const Center(
              child: Icon(
                Icons.movie_rounded,
                color: Colors.white38,
                size: 26,
              ),
            ),
    );
  }
}

class _ContenidoUnaFilaMiniReproductor extends StatelessWidget {
  final GestorPipGlobal gestor;
  final TamanoMiniReproductor tamano;

  const _ContenidoUnaFilaMiniReproductor({
    required this.gestor,
    required this.tamano,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ValueListenableBuilder<String>(
            valueListenable: gestor.tituloVideo,
            builder: (context, titulo, _) {
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      titulo.isEmpty ? 'Reproduciendo video' : titulo,
                      maxLines: tamano.maxLineasTitulo,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ColoresApp.textoPrincipal,
                        fontSize: tamano.tamanoTitulo,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Toca para expandir',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ColoresApp.textoAtenuado,
                      fontSize: tamano.tamanoSubtitulo,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(width: 6),
        _BotonPlayPauseMini(gestor: gestor, tamano: tamano),
        const SizedBox(width: 4),
        _BotonCerrarMini(gestor: gestor, tamano: tamano),
      ],
    );
  }
}

class _ContenidoDosFilasMiniReproductor extends StatelessWidget {
  final GestorPipGlobal gestor;
  final TamanoMiniReproductor tamano;

  const _ContenidoDosFilasMiniReproductor({
    required this.gestor,
    required this.tamano,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: ValueListenableBuilder<String>(
              valueListenable: gestor.tituloVideo,
              builder: (context, titulo, _) {
                return Text(
                  titulo.isEmpty ? 'Reproduciendo video' : titulo,
                  maxLines: tamano.maxLineasTitulo,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: ColoresApp.textoPrincipal,
                    fontSize: tamano.tamanoTitulo,
                    fontWeight: FontWeight.w600,
                    height: 1.18,
                    letterSpacing: 0.1,
                  ),
                );
              },
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final mostrarTextoExpandir = constraints.maxWidth >= 145;
            return Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (mostrarTextoExpandir) ...[
                  const Expanded(
                    child: Text(
                      'Expandir',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ColoresApp.textoAtenuado,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                _BotonPlayPauseMini(gestor: gestor, tamano: tamano),
                const SizedBox(width: 6),
                _BotonCerrarMini(gestor: gestor, tamano: tamano),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _BotonPlayPauseMini extends StatelessWidget {
  final GestorPipGlobal gestor;
  final TamanoMiniReproductor tamano;

  const _BotonPlayPauseMini({required this.gestor, required this.tamano});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: gestor.estaReproduciendo,
      builder: (context, reproduciendo, _) {
        final tam = tamano.tamanoBotonPlay;
        return Semantics(
          button: true,
          label: reproduciendo ? 'Pausar' : 'Reproducir',
          child: Material(
            color: Colors.white.withValues(alpha: 0.10),
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: gestor.alternarPlayPause,
              child: SizedBox(
                width: tam,
                height: tam,
                child: Icon(
                  reproduciendo
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: tamano.tamanoIconoPlay,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BotonCerrarMini extends StatelessWidget {
  final GestorPipGlobal gestor;
  final TamanoMiniReproductor tamano;

  const _BotonCerrarMini({required this.gestor, required this.tamano});

  @override
  Widget build(BuildContext context) {
    final tam = (tamano.tamanoBotonPlay - 4).clamp(32.0, 38.0);
    return Semantics(
      button: true,
      label: 'Cerrar reproductor',
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: gestor.cerrar,
          child: SizedBox(
            width: tam,
            height: tam,
            child: Icon(
              Icons.close_rounded,
              color: Colors.white70,
              size: tamano.tamanoIconoCerrar,
            ),
          ),
        ),
      ),
    );
  }
}
