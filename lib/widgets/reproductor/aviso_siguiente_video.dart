import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constantes/colores_app.dart';
import '../../modelos/modelo_aviso_siguiente_video.dart';
import '../../modelos/modelo_opciones_reproduccion.dart';
import '../../modelos/modelo_video.dart';
import '../../servicios/servicio_miniaturas_video.dart';
import '../../servicios/servicio_preferencias.dart';

/// Función inyectable para extraer un frame ligero (útil para pruebas deterministas).
typedef ExtractorFrameAviso =
    Future<Uint8List?> Function(String rutaVideo, int tiempoMs);

/// Mini tarjeta flotante estilo cortinilla de TV ("A continuación") que aparece
/// en la esquina elegida antes de terminar el video actual, presenta N frames
/// aleatorios del siguiente video con transición suave, mantiene 2 s finales
/// tras el último frame y desaparece automáticamente mostrando su duración
/// en una mini barra inferior animada a 144 Hz.
class AvisoSiguienteVideo extends StatefulWidget {
  final ModeloVideo siguienteVideo;
  final ConfigAvisoSiguienteVideo configuracion;
  final bool controlesVisibles;
  final bool esHorizontal;
  final VoidCallback alReproducirSiguiente;
  final VoidCallback alCerrar;
  final VoidCallback alFinalizarCiclo;
  final ExtractorFrameAviso? extractorFrame;
  final math.Random? generadorAleatorio;

  const AvisoSiguienteVideo({
    super.key,
    required this.siguienteVideo,
    required this.configuracion,
    required this.controlesVisibles,
    required this.esHorizontal,
    required this.alReproducirSiguiente,
    required this.alCerrar,
    required this.alFinalizarCiclo,
    this.extractorFrame,
    this.generadorAleatorio,
  });

  @override
  State<AvisoSiguienteVideo> createState() => _AvisoSiguienteVideoState();
}

class _AvisoSiguienteVideoState extends State<AvisoSiguienteVideo>
    with TickerProviderStateMixin {
  late final AnimationController _controladorEntrada;
  late final AnimationController _controladorDuracion;
  late final Animation<double> _opacidadEntrada;
  late final Animation<Offset> _deslizamientoEntrada;

  final List<Uint8List> _framesExtraidos = <Uint8List>[];
  String? _rutaMiniaturaFallback;
  Timer? _timerFrames;
  Timer? _timerCierreFinal;
  int _pasoActual = 0;
  bool _cerrando = false;
  bool _desechado = false;

  @override
  void initState() {
    super.initState();
    _rutaMiniaturaFallback = ServicioMiniaturasVideo.obtenerMiniaturaEnMemoria(
      widget.siguienteVideo,
    );

    _controladorEntrada = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      reverseDuration: const Duration(milliseconds: 190),
    );
    _opacidadEntrada = CurvedAnimation(
      parent: _controladorEntrada,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final desplazamientoX = widget.configuracion.posicion.esDerecha
        ? 0.16
        : -0.16;
    _deslizamientoEntrada = Tween<Offset>(
      begin: Offset(desplazamientoX, 0.0),
      end: Offset.zero,
    ).animate(_opacidadEntrada);

    _controladorDuracion = AnimationController(
      vsync: this,
      duration: widget.configuracion.duracionTotalAnuncio,
    );

    unawaited(_controladorEntrada.forward());
    unawaited(_controladorDuracion.forward());
    _iniciarPresentacionFrames();
  }

  void _iniciarPresentacionFrames() {
    final totalFrames = widget.configuracion.cantidadFrames;
    final duracionFrame = widget.configuracion.duracionPorFrame;

    final timestamps = ConfigAvisoSiguienteVideo.generarTimestampsAleatorios(
      duracionMs: widget.siguienteVideo.duracionTotalMs,
      cantidad: totalFrames,
      random: widget.generadorAleatorio,
    );
    unawaited(_extraerFramesSecuencialmente(timestamps));

    if (totalFrames <= 1) {
      _programarCierreFinal(
        duracionFrame +
            const Duration(
              seconds: ConfigAvisoSiguienteVideo.segundosCierreFinal,
            ),
      );
      return;
    }

    _timerFrames = Timer.periodic(duracionFrame, (timer) {
      if (_desechado || _cerrando) {
        timer.cancel();
        return;
      }
      if (_pasoActual + 1 < totalFrames) {
        setState(() => _pasoActual++);
      } else {
        timer.cancel();
        // Tras mostrar el último frame durante su intervalo, espera 2 s y cierra.
        _programarCierreFinal(
          const Duration(
            seconds: ConfigAvisoSiguienteVideo.segundosCierreFinal,
          ),
        );
      }
    });
  }

  void _programarCierreFinal(Duration espera) {
    _timerCierreFinal?.cancel();
    _timerCierreFinal = Timer(espera, () {
      if (_desechado || _cerrando) return;
      unawaited(_cerrarConAnimacion(porFinDeCiclo: true));
    });
  }

  Future<void> _extraerFramesSecuencialmente(List<int> timestamps) async {
    final extractor =
        widget.extractorFrame ??
        (String ruta, int ms) => ServicioMiniaturasVideo.extraerFrameEnTiempo(
          ruta,
          tiempoMs: ms,
          maxWidth: 280,
          quality: 72,
        );

    for (final tiempoMs in timestamps) {
      if (_desechado || _cerrando) return;
      final bytes = await extractor(widget.siguienteVideo.ruta, tiempoMs);
      if (_desechado || _cerrando) return;
      if (bytes != null && bytes.isNotEmpty) {
        setState(() {
          _framesExtraidos.add(bytes);
        });
      }
    }
  }

  Future<void> _cerrarConAnimacion({required bool porFinDeCiclo}) async {
    if (_cerrando || _desechado) return;
    _cerrando = true;
    _timerFrames?.cancel();
    _timerCierreFinal?.cancel();
    _controladorDuracion.stop();

    final sinAnimacion = mounted && MediaQuery.disableAnimationsOf(context);
    if (!sinAnimacion && mounted) {
      try {
        await _controladorEntrada.reverse();
      } catch (_) {}
    }
    if (_desechado || !mounted) return;
    if (porFinDeCiclo) {
      widget.alFinalizarCiclo();
    } else {
      widget.alCerrar();
    }
  }

  @override
  void dispose() {
    _desechado = true;
    _timerFrames?.cancel();
    _timerCierreFinal?.cancel();
    _framesExtraidos.clear();
    _controladorEntrada.dispose();
    _controladorDuracion.dispose();
    super.dispose();
  }

  Uint8List? _obtenerFrameActual() {
    if (_framesExtraidos.isEmpty) return null;
    final idx = _pasoActual < _framesExtraidos.length
        ? _pasoActual
        : _framesExtraidos.length - 1;
    return _framesExtraidos[idx];
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);
    final posicion = widget.configuracion.posicion;
    final anchoTarjeta = widget.esHorizontal ? 186.0 : 168.0;
    final duracionMovimiento = sinAnimacion
        ? Duration.zero
        : const Duration(milliseconds: 200);

    return ValueListenableBuilder<EstiloControlesReproductor>(
      valueListenable: ServicioPreferencias.estiloControlesReproductorNotifier,
      builder: (context, estiloHud, _) {
        final double? topOffset;
        final double? bottomOffset;
        if (posicion.esSuperior) {
          topOffset =
              insets.top + (widget.controlesVisibles ? 58.0 : 14.0);
          bottomOffset = null;
        } else {
          final alturaInferiorHud = estiloHud.esMinimalista ? 64.0 : 108.0;
          bottomOffset =
              insets.bottom +
              (widget.controlesVisibles ? alturaInferiorHud : 18.0);
          topOffset = null;
        }

        final double? leftOffset = posicion.esDerecha
            ? null
            : (insets.left + 14.0);
        final double? rightOffset = posicion.esDerecha
            ? (insets.right + 14.0)
            : null;

        final frameActual = _obtenerFrameActual();
        final indiceVisual = _framesExtraidos.isEmpty
            ? -1
            : (_pasoActual < _framesExtraidos.length
                  ? _pasoActual
                  : _framesExtraidos.length - 1);

        return AnimatedPositioned(
          duration: duracionMovimiento,
          curve: Curves.easeOutCubic,
          top: topOffset,
          bottom: bottomOffset,
          left: leftOffset,
          right: rightOffset,
          child: RepaintBoundary(
            child: FadeTransition(
              opacity: sinAnimacion
                  ? const AlwaysStoppedAnimation<double>(1.0)
                  : _opacidadEntrada,
              child: SlideTransition(
                position: sinAnimacion
                    ? const AlwaysStoppedAnimation<Offset>(Offset.zero)
                    : _deslizamientoEntrada,
                child: _TarjetaAvisoSiguiente(
                  ancho: anchoTarjeta,
                  tituloSiguiente: widget.siguienteVideo.nombreSinExtension,
                  frameBytes: frameActual,
                  indiceVisual: indiceVisual,
                  pasoActual: _pasoActual,
                  totalFrames: widget.configuracion.cantidadFrames,
                  rutaFallback: _rutaMiniaturaFallback,
                  sinAnimacion: sinAnimacion,
                  controladorDuracion: _controladorDuracion,
                  alReproducir: () {
                    unawaited(HapticFeedback.selectionClick());
                    widget.alReproducirSiguiente();
                  },
                  alDescartar: () {
                    unawaited(HapticFeedback.selectionClick());
                    unawaited(_cerrarConAnimacion(porFinDeCiclo: false));
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TarjetaAvisoSiguiente extends StatelessWidget {
  final double ancho;
  final String tituloSiguiente;
  final Uint8List? frameBytes;
  final int indiceVisual;
  final int pasoActual;
  final int totalFrames;
  final String? rutaFallback;
  final bool sinAnimacion;
  final AnimationController controladorDuracion;
  final VoidCallback alReproducir;
  final VoidCallback alDescartar;

  const _TarjetaAvisoSiguiente({
    required this.ancho,
    required this.tituloSiguiente,
    required this.frameBytes,
    required this.indiceVisual,
    required this.pasoActual,
    required this.totalFrames,
    required this.rutaFallback,
    required this.sinAnimacion,
    required this.controladorDuracion,
    required this.alReproducir,
    required this.alDescartar,
  });

  @override
  Widget build(BuildContext context) {
    final acento = ColoresApp.acentoPrimario;

    return Semantics(
      container: true,
      label: 'A continuación: $tituloSiguiente',
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: ancho,
          decoration: BoxDecoration(
            color: const Color(0xDC0A0D14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: 0.9,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x99000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11.2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Encabezado compacto: "A CONTINUACIÓN" + cerrar
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(8, 5, 4, 4),
                  child: Row(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: acento,
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox(width: 5.5, height: 5.5),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          'A CONTINUACIÓN',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: acento,
                            fontSize: 9.2,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.75,
                          ),
                        ),
                      ),
                      Tooltip(
                        message: 'Ocultar aviso',
                        child: InkWell(
                          onTap: alDescartar,
                          borderRadius: BorderRadius.circular(12),
                          child: const SizedBox(
                            width: 22,
                            height: 22,
                            child: Icon(
                              Icons.close_rounded,
                              color: Colors.white60,
                              size: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Miniatura 16:9 con slideshow de frames aleatorios + título tocables
                InkWell(
                  onTap: alReproducir,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(7, 0, 7, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(7),
                          child: AspectRatio(
                            aspectRatio: 16 / 9,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                AnimatedSwitcher(
                                  duration: sinAnimacion
                                      ? Duration.zero
                                      : const Duration(milliseconds: 280),
                                  switchInCurve: Curves.easeOut,
                                  switchOutCurve: Curves.easeIn,
                                  child: _construirImagenPreview(),
                                ),
                                // Gradiente sutil inferior para legibilidad de pastillas
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Color(0x88000000),
                                      ],
                                      stops: [0.55, 1.0],
                                    ),
                                  ),
                                ),
                                // Botón play discreto en esquina inferior izquierda
                                Align(
                                  alignment: AlignmentDirectional.bottomStart,
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.58,
                                        ),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: Icon(
                                          Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                // Contador compacto del frame actual (ej. 3/8)
                                Align(
                                  alignment: AlignmentDirectional.bottomEnd,
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.62,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4.5,
                                          vertical: 1.5,
                                        ),
                                        child: Text(
                                          '${(pasoActual + 1).clamp(1, totalFrames)}/$totalFrames',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          tituloSiguiente,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            height: 1.22,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 3. Mini barra de duración inferior aislada a 144 Hz
                RepaintBoundary(
                  child: SizedBox(
                    height: 3,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                      child: AnimatedBuilder(
                        animation: controladorDuracion,
                        builder: (context, _) {
                          final restante = (1.0 - controladorDuracion.value)
                              .clamp(0.0, 1.0);
                          return Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: FractionallySizedBox(
                              widthFactor: restante,
                              heightFactor: 1.0,
                              child: ColoredBox(color: acento),
                            ),
                          );
                        },
                      ),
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

  Widget _construirImagenPreview() {
    if (frameBytes != null) {
      return Image.memory(
        frameBytes!,
        key: ValueKey('frame_$indiceVisual'),
        fit: BoxFit.cover,
        cacheWidth: 280,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const _PlaceholderMiniAviso(),
      );
    }
    if (rutaFallback != null && rutaFallback!.isNotEmpty) {
      return Image.file(
        File(rutaFallback!),
        key: const ValueKey('fallback_miniatura'),
        fit: BoxFit.cover,
        cacheWidth: 280,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const _PlaceholderMiniAviso(),
      );
    }
    return const _PlaceholderMiniAviso(key: ValueKey('placeholder_aviso'));
  }
}

class _PlaceholderMiniAviso extends StatelessWidget {
  const _PlaceholderMiniAviso({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: ColoresApp.fondoTarjeta,
      child: Center(
        child: Icon(
          Icons.movie_creation_outlined,
          color: Colors.white30,
          size: 22,
        ),
      ),
    );
  }
}
