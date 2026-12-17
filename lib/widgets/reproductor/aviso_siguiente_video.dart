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

/// Mini tarjeta flotante estilo cortinilla de TV ("A continuación") optimizada
/// para cero micro-trabones durante la reproducción a 60/120/144 Hz:
///
/// - Acepta [framesPrecargados] ya decodificados antes de mostrarse (cero contención VPU).
/// - Usa `CustomPainter(repaint:)` para la barra inferior (0 rebuilds y 0 layout por frame).
/// - Usa `Image.opacity` sin `FadeTransition`/`AnimatedSwitcher` (0 `saveLayer` GPU).
/// - Sin `BoxShadow` pesado sobre la textura hardware de video.
class AvisoSiguienteVideo extends StatefulWidget {
  final ModeloVideo siguienteVideo;
  final ConfigAvisoSiguienteVideo configuracion;
  final bool controlesVisibles;
  final bool esHorizontal;
  final VoidCallback alReproducirSiguiente;
  final VoidCallback alCerrar;
  final VoidCallback alFinalizarCiclo;
  final List<Uint8List>? framesPrecargados;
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
    this.framesPrecargados,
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

  /// Notificadores aislados para no reconstruir toda la tarjeta al cambiar de frame.
  final ValueNotifier<int> _pasoActualNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _versionFramesNotifier = ValueNotifier<int>(0);

  final List<Uint8List> _framesExtraidos = <Uint8List>[];
  String? _rutaMiniaturaFallback;
  Timer? _timerFrames;
  Timer? _timerCierreFinal;
  bool _cerrando = false;
  bool _desechado = false;

  @override
  void initState() {
    super.initState();
    _rutaMiniaturaFallback = ServicioMiniaturasVideo.obtenerMiniaturaEnMemoria(
      widget.siguienteVideo,
    );

    if (widget.framesPrecargados != null &&
        widget.framesPrecargados!.isNotEmpty) {
      _framesExtraidos.addAll(widget.framesPrecargados!);
    }

    _controladorEntrada = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _opacidadEntrada = CurvedAnimation(
      parent: _controladorEntrada,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final desplazamientoX = widget.configuracion.posicion.esDerecha
        ? 0.14
        : -0.14;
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

    if (_framesExtraidos.isNotEmpty) {
      // Pre-decodificar las imágenes ya precargadas para que el cambio sea instantáneo
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_desechado && mounted) {
          unawaited(_predecodificarFramesEnMemoria(_framesExtraidos));
        }
      });
    } else {
      final timestamps = ConfigAvisoSiguienteVideo.generarTimestampsAleatorios(
        duracionMs: widget.siguienteVideo.duracionTotalMs,
        cantidad: totalFrames,
        random: widget.generadorAleatorio,
      );
      unawaited(_cargarFramesEnSegundoPlano(timestamps));
    }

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
      final pasoActual = _pasoActualNotifier.value;
      if (pasoActual + 1 < totalFrames) {
        _pasoActualNotifier.value = pasoActual + 1;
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

  Future<void> _cargarFramesEnSegundoPlano(List<int> timestamps) async {
    if (widget.extractorFrame != null) {
      for (final tiempoMs in timestamps) {
        if (_desechado || _cerrando) return;
        final bytes = await widget.extractorFrame!(
          widget.siguienteVideo.ruta,
          tiempoMs,
        );
        if (_desechado || _cerrando) return;
        if (bytes != null && bytes.isNotEmpty) {
          _framesExtraidos.add(bytes);
          _versionFramesNotifier.value++;
          unawaited(_predecodificarUno(bytes));
        }
      }
      return;
    }

    // En Android usa sesión única nativa de prioridad mínima (OPTION_CLOSEST_SYNC)
    final lote = await ServicioMiniaturasVideo.extraerFramesLoteParaAviso(
      widget.siguienteVideo.ruta,
      tiemposMs: timestamps,
      anchoMax: 220,
      calidad: 65,
      pausaEntreFramesMs: 120,
    );
    if (_desechado || _cerrando || lote.isEmpty) return;

    _framesExtraidos
      ..clear()
      ..addAll(lote);
    _versionFramesNotifier.value++;
    unawaited(_predecodificarFramesEnMemoria(lote));
  }

  Future<void> _predecodificarFramesEnMemoria(List<Uint8List> frames) async {
    for (final bytes in frames) {
      if (_desechado || _cerrando || !mounted) return;
      await _predecodificarUno(bytes);
    }
  }

  Future<void> _predecodificarUno(Uint8List bytes) async {
    if (_desechado || !mounted) return;
    try {
      await precacheImage(
        ResizeImage(MemoryImage(bytes), width: 220),
        context,
      );
    } catch (_) {}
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
    _pasoActualNotifier.dispose();
    _versionFramesNotifier.dispose();
    _controladorEntrada.dispose();
    _controladorDuracion.dispose();
    super.dispose();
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
                  framesExtraidos: _framesExtraidos,
                  pasoActualNotifier: _pasoActualNotifier,
                  versionFramesNotifier: _versionFramesNotifier,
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
  final List<Uint8List> framesExtraidos;
  final ValueNotifier<int> pasoActualNotifier;
  final ValueNotifier<int> versionFramesNotifier;
  final int totalFrames;
  final String? rutaFallback;
  final bool sinAnimacion;
  final AnimationController controladorDuracion;
  final VoidCallback alReproducir;
  final VoidCallback alDescartar;

  const _TarjetaAvisoSiguiente({
    required this.ancho,
    required this.tituloSiguiente,
    required this.framesExtraidos,
    required this.pasoActualNotifier,
    required this.versionFramesNotifier,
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
        child: SizedBox(
          width: ancho,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xEB0A0D14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.16),
                width: 0.9,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11.2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Encabezado compacto estático: "A CONTINUACIÓN" + cerrar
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

                  // 2. Miniatura 16:9 aislada (cero saveLayer) + título tocables
                  InkWell(
                    onTap: alReproducir,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        7,
                        0,
                        7,
                        6,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RepaintBoundary(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: AspectRatio(
                                aspectRatio: 16 / 9,
                                child: _VisorFramesSinSaveLayer(
                                  framesExtraidos: framesExtraidos,
                                  pasoActualNotifier: pasoActualNotifier,
                                  versionFramesNotifier: versionFramesNotifier,
                                  totalFrames: totalFrames,
                                  rutaFallback: rutaFallback,
                                  sinAnimacion: sinAnimacion,
                                ),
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

                  // 3. Mini barra de duración inferior con CustomPainter (0 rebuilds / 0 layout a 144 Hz)
                  RepaintBoundary(
                    child: SizedBox(
                      height: 3,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _PintorBarraDuracionAviso(
                          progreso: controladorDuracion,
                          colorBarra: acento,
                        ),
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

/// Visor de frames aislado que usa `Image.opacity` (alpha directo en `Paint`,
/// sin `saveLayer` GPU) y escucha únicamente el índice de frame y disponibilidad.
class _VisorFramesSinSaveLayer extends StatefulWidget {
  final List<Uint8List> framesExtraidos;
  final ValueNotifier<int> pasoActualNotifier;
  final ValueNotifier<int> versionFramesNotifier;
  final int totalFrames;
  final String? rutaFallback;
  final bool sinAnimacion;

  const _VisorFramesSinSaveLayer({
    required this.framesExtraidos,
    required this.pasoActualNotifier,
    required this.versionFramesNotifier,
    required this.totalFrames,
    required this.rutaFallback,
    required this.sinAnimacion,
  });

  @override
  State<_VisorFramesSinSaveLayer> createState() =>
      _VisorFramesSinSaveLayerState();
}

class _VisorFramesSinSaveLayerState extends State<_VisorFramesSinSaveLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controladorTransicion;
  Uint8List? _frameAnterior;
  Uint8List? _frameActual;

  @override
  void initState() {
    super.initState();
    _controladorTransicion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1.0,
    );
    _sincronizarFrame(animar: false);
    widget.pasoActualNotifier.addListener(_alCambiarPasoOFrames);
    widget.versionFramesNotifier.addListener(_alCambiarPasoOFrames);
  }

  @override
  void dispose() {
    widget.pasoActualNotifier.removeListener(_alCambiarPasoOFrames);
    widget.versionFramesNotifier.removeListener(_alCambiarPasoOFrames);
    _controladorTransicion.dispose();
    super.dispose();
  }

  void _alCambiarPasoOFrames() {
    if (!mounted) return;
    _sincronizarFrame(animar: !widget.sinAnimacion);
  }

  void _sincronizarFrame({required bool animar}) {
    final lista = widget.framesExtraidos;
    Uint8List? nuevo;
    if (lista.isNotEmpty) {
      final paso = widget.pasoActualNotifier.value;
      final idx = paso < lista.length ? paso : lista.length - 1;
      nuevo = lista[idx];
    }

    final cambioImagen = !identical(nuevo, _frameActual);
    setState(() {
      if (cambioImagen && nuevo != null) {
        _frameAnterior = _frameActual;
        _frameActual = nuevo;
      }
    });

    if (cambioImagen && nuevo != null && animar && _frameAnterior != null) {
      _controladorTransicion.forward(from: 0.0);
    } else if (cambioImagen) {
      _controladorTransicion.value = 1.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final paso = (widget.pasoActualNotifier.value + 1).clamp(
      1,
      widget.totalFrames,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        if (_frameActual == null)
          _construirFallback()
        else ...[
          if (_frameAnterior != null)
            Image.memory(
              _frameAnterior!,
              fit: BoxFit.cover,
              cacheWidth: 220,
              filterQuality: FilterQuality.low,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const _PlaceholderMiniAviso(),
            ),
          Image.memory(
            _frameActual!,
            fit: BoxFit.cover,
            cacheWidth: 220,
            filterQuality: FilterQuality.low,
            gaplessPlayback: true,
            opacity: widget.sinAnimacion
                ? const AlwaysStoppedAnimation<double>(1.0)
                : _controladorTransicion,
            errorBuilder: (_, _, _) => const _PlaceholderMiniAviso(),
          ),
        ],
        // Gradiente sutil inferior para legibilidad de pastillas
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0x88000000)],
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
                color: Colors.black.withValues(alpha: 0.58),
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
                color: Colors.black.withValues(alpha: 0.62),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4.5,
                  vertical: 1.5,
                ),
                child: Text(
                  '$paso/${widget.totalFrames}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _construirFallback() {
    final ruta = widget.rutaFallback;
    if (ruta != null && ruta.isNotEmpty) {
      return Image.file(
        File(ruta),
        fit: BoxFit.cover,
        cacheWidth: 220,
        filterQuality: FilterQuality.low,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const _PlaceholderMiniAviso(),
      );
    }
    return const _PlaceholderMiniAviso();
  }
}

/// Pintor de barra de duración con cero alocaciones por fotograma y cero layout passes.
class _PintorBarraDuracionAviso extends CustomPainter {
  final Animation<double> progreso;
  final Color colorBarra;
  final Paint _pinturaFondo;
  final Paint _pinturaBarra;

  _PintorBarraDuracionAviso({
    required this.progreso,
    required this.colorBarra,
  }) : _pinturaFondo = Paint()..color = const Color(0x24FFFFFF),
       _pinturaBarra = Paint()..color = colorBarra,
       super(repaint: progreso);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, _pinturaFondo);
    final restante = (1.0 - progreso.value).clamp(0.0, 1.0);
    if (restante <= 0.0) return;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width * restante, size.height),
      _pinturaBarra,
    );
  }

  @override
  bool shouldRepaint(covariant _PintorBarraDuracionAviso oldDelegate) {
    return oldDelegate.progreso != progreso ||
        oldDelegate.colorBarra != colorBarra;
  }
}

class _PlaceholderMiniAviso extends StatelessWidget {
  const _PlaceholderMiniAviso();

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
