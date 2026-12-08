import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constantes/colores_app.dart';
import '../../modelos/modelo_video.dart';
import '../../servicios/servicio_almacenamiento_video.dart';
import '../../servicios/servicio_duracion_video.dart';
import '../../servicios/servicio_miniaturas_video.dart';
import '../../servicios/servicio_preferencias.dart';
import 'panel_acoplado_reproductor.dart';

/// Carrusel horizontal compacto "Más videos" que emerge desde el borde inferior
/// del reproductor (estilo YouTube minimalista), mostrando únicamente tarjetas
/// de video 16:9 sin tapar la zona principal del video en reproducción.
class CarruselMasVideosReproductor extends StatefulWidget {
  final List<ModeloVideo> listaVideos;
  final int indiceActual;
  final void Function(ModeloVideo video, int nuevoIndice) alSeleccionarVideo;
  final VoidCallback? alAbrirListaCompleta;

  const CarruselMasVideosReproductor({
    super.key,
    required this.listaVideos,
    required this.indiceActual,
    required this.alSeleccionarVideo,
    this.alAbrirListaCompleta,
  });

  /// Despliega el carrusel desde el borde inferior con animación GPU a 144Hz.
  static Future<void> mostrar(
    BuildContext context, {
    required List<ModeloVideo> listaVideos,
    required int indiceActual,
    required void Function(ModeloVideo video, int nuevoIndice)
    alSeleccionarVideo,
    VoidCallback? alAbrirListaCompleta,
  }) {
    final reducirMovimiento = MediaQuery.disableAnimationsOf(context);
    return Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: true,
        barrierLabel: 'Cerrar carrusel de videos',
        barrierColor: const Color(0x2E000000),
        transitionDuration: reducirMovimiento
            ? Duration.zero
            : PanelAcopladoReproductor.duracionEntrada,
        reverseTransitionDuration: reducirMovimiento
            ? Duration.zero
            : PanelAcopladoReproductor.duracionSalida,
        pageBuilder: (ctx, anim, secondaryAnim) {
          return Align(
            alignment: Alignment.bottomCenter,
            child: RepaintBoundary(
              child: CarruselMasVideosReproductor(
                listaVideos: listaVideos,
                indiceActual: indiceActual,
                alSeleccionarVideo: alSeleccionarVideo,
                alAbrirListaCompleta: alAbrirListaCompleta,
              ),
            ),
          );
        },
        transitionsBuilder: (ctx, anim, secondaryAnim, child) {
          if (reducirMovimiento) return child;
          return TransicionDeslizamientoPanel(
            animation: anim,
            tween: PanelAcopladoReproductor.tweenInferior,
            child: child,
          );
        },
      ),
    );
  }

  @override
  State<CarruselMasVideosReproductor> createState() =>
      _CarruselMasVideosReproductorState();
}

class _CarruselMasVideosReproductorState
    extends State<CarruselMasVideosReproductor> {
  static const double _separacionTarjetas = 10.0;

  late final List<ModeloVideo> _videos;
  late final int _indiceActual;
  ScrollController? _controladorScroll;
  Timer? _timerRefrescoMetadatos;
  double _arrastreVerticalAcumulado = 0.0;
  bool _cerrandoPorGesto = false;

  @override
  void initState() {
    super.initState();
    _videos = List<ModeloVideo>.from(widget.listaVideos);
    _indiceActual = _videos.isEmpty
        ? 0
        : widget.indiceActual.clamp(0, _videos.length - 1);

    // Diferir I/O y refresco de duraciones hasta completar la animación de entrada
    _timerRefrescoMetadatos = Timer(
      PanelAcopladoReproductor.duracionEntrada,
      () {
        if (mounted) {
          unawaited(_refrescarMetadatos());
        }
      },
    );
  }

  ScrollController _obtenerScrollController(double anchoTarjeta) {
    if (_controladorScroll != null) return _controladorScroll!;
    final offsetInicial = _indiceActual > 0
        ? math.max(
            0.0,
            (_indiceActual * (anchoTarjeta + _separacionTarjetas)) - 20.0,
          )
        : 0.0;
    _controladorScroll = ScrollController(initialScrollOffset: offsetInicial);
    return _controladorScroll!;
  }

  Future<void> _refrescarMetadatos() async {
    try {
      await ServicioMiniaturasVideo.inicializar();
      if (!mounted) return;

      final actual = (_indiceActual >= 0 && _indiceActual < _videos.length)
          ? _videos[_indiceActual]
          : null;
      final posVivo = actual?.posicionGuardadaMs ?? 0;
      final durVivo = actual?.duracionTotalMs ?? 0;

      await ServicioPreferencias.enriquecerVideosConProgreso(_videos);
      if (actual != null) {
        if (durVivo > 0) actual.duracionTotalMs = durVivo;
        if (posVivo > 0 && !actual.estaCompletado) {
          actual.posicionGuardadaMs = posVivo;
        }
      }
      if (!mounted) return;
      setState(() {});

      final huboCambios =
          await ServicioAlmacenamientoVideo.completarDuracionesFaltantes(
            _videos,
          );
      if (huboCambios && mounted) {
        setState(() {});
      }
    } catch (_) {}
  }

  void _cerrarCarrusel() {
    if (_cerrandoPorGesto || !mounted) return;
    _cerrandoPorGesto = true;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _timerRefrescoMetadatos?.cancel();
    _controladorScroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tamano = MediaQuery.sizeOf(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final modoUltraCompacto = tamano.height < 420.0;
    final double anchoTarjeta = modoUltraCompacto ? 140.0 : 154.0;
    final double altoMiniatura = anchoTarjeta * 9.0 / 16.0;
    final int maxLineasTitulo = modoUltraCompacto ? 1 : 2;
    final double altoTituloEstimado =
        (textScaler.scale(11.5) * 1.25 * maxLineasTitulo).ceilToDouble();
    final double altoLista = altoMiniatura + 5.0 + altoTituloEstimado + 10.0;
    final scrollController = _obtenerScrollController(anchoTarjeta);

    final contenido = SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _TiradorCarrusel(),
          _EncabezadoCarruselMasVideos(
            cantidadVideos: _videos.length,
            alAbrirListaCompleta: widget.alAbrirListaCompleta != null
                ? () {
                    unawaited(HapticFeedback.selectionClick());
                    Navigator.of(context).pop();
                    widget.alAbrirListaCompleta?.call();
                  }
                : null,
            alCerrar: _cerrarCarrusel,
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: altoLista,
            child: _videos.isEmpty
                ? const Center(
                    child: Text(
                      'No hay otros videos en esta lista',
                      style: TextStyle(
                        color: ColoresApp.textoSecundario,
                        fontSize: 12.5,
                      ),
                    ),
                  )
                : ListView.separated(
                    controller: scrollController,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 14, 8),
                    cacheExtent: 280,
                    addAutomaticKeepAlives: false,
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    itemCount: _videos.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: _separacionTarjetas),
                    itemBuilder: (context, index) {
                      final video = _videos[index];
                      final esActual = index == _indiceActual;
                      return RepaintBoundary(
                        key: ValueKey(video.ruta),
                        child: _TarjetaCarruselVideo(
                          video: video,
                          ancho: anchoTarjeta,
                          altoMiniatura: altoMiniatura,
                          maxLineasTitulo: maxLineasTitulo,
                          esActual: esActual,
                          alPresionar: () {
                            unawaited(HapticFeedback.selectionClick());
                            Navigator.of(context).pop();
                            if (!esActual) {
                              widget.alSeleccionarVideo(video, index);
                            }
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );

    return Material(
      color: Colors.transparent,
      child: GestureDetector(
        onVerticalDragStart: (_) {
          _arrastreVerticalAcumulado = 0.0;
        },
        onVerticalDragUpdate: (details) {
          _arrastreVerticalAcumulado += details.delta.dy;
          if (_arrastreVerticalAcumulado > 56.0) {
            _cerrarCarrusel();
          }
        },
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0.0) > 320.0) {
            _cerrarCarrusel();
          }
          _arrastreVerticalAcumulado = 0.0;
        },
        child: ValueListenableBuilder<double>(
          valueListenable: ServicioPreferencias.opacidadPanelesNotifier,
          child: contenido,
          builder: (context, opacidad, child) {
            return DecoratedBox(
              decoration: BoxDecoration(
                color: ServicioPreferencias.colorFondoPanelReproductor(
                  opacidad,
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withValues(alpha: 0.16),
                    width: 1.0,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 8,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: child,
            );
          },
        ),
      ),
    );
  }
}

class _TiradorCarrusel extends StatelessWidget {
  const _TiradorCarrusel();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 7, bottom: 2),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.28),
            borderRadius: BorderRadius.circular(2),
          ),
          child: const SizedBox(width: 34, height: 3.5),
        ),
      ),
    );
  }
}

class _EncabezadoCarruselMasVideos extends StatelessWidget {
  final int cantidadVideos;
  final VoidCallback? alAbrirListaCompleta;
  final VoidCallback alCerrar;

  const _EncabezadoCarruselMasVideos({
    required this.cantidadVideos,
    this.alAbrirListaCompleta,
    required this.alCerrar,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 2, 6, 2),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: ColoresApp.acentoPrimario.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Padding(
              padding: EdgeInsets.all(4.5),
              child: Icon(
                Icons.video_library_rounded,
                color: ColoresApp.acentoPrimario,
                size: 14,
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Text(
            'Más videos',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.15,
            ),
          ),
          const SizedBox(width: 7),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              child: Text(
                '$cantidadVideos',
                style: const TextStyle(
                  color: ColoresApp.textoSecundario,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          const Spacer(),
          if (alAbrirListaCompleta != null)
            IconButton(
              icon: const Icon(
                Icons.format_list_bulleted_rounded,
                color: Colors.white70,
                size: 19,
              ),
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.all(6),
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              tooltip: 'Ver lista completa',
              onPressed: alAbrirListaCompleta,
            ),
          IconButton(
            icon: const Icon(
              Icons.close_rounded,
              color: Colors.white70,
              size: 19,
            ),
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            tooltip: 'Cerrar',
            onPressed: alCerrar,
          ),
        ],
      ),
    );
  }
}

class _TarjetaCarruselVideo extends StatelessWidget {
  final ModeloVideo video;
  final double ancho;
  final double altoMiniatura;
  final int maxLineasTitulo;
  final bool esActual;
  final VoidCallback alPresionar;

  const _TarjetaCarruselVideo({
    required this.video,
    required this.ancho,
    required this.altoMiniatura,
    required this.maxLineasTitulo,
    required this.esActual,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    final enMemoria = ServicioDuracionVideo.obtenerDuracionEnMemoria(video);
    if (enMemoria != null) {
      return _construirTarjeta(duracionMs: enMemoria);
    }

    return FutureBuilder<int>(
      future: ServicioDuracionVideo.obtenerDuracion(video),
      builder: (context, snapshot) {
        final duracionMs = snapshot.data ?? video.duracionTotalMs;
        return _construirTarjeta(duracionMs: duracionMs);
      },
    );
  }

  Widget _construirTarjeta({required int duracionMs}) {
    final estaCompletado = video.estaCompletado;
    final tieneProgreso =
        video.tieneProgreso ||
        (esActual &&
            !estaCompletado &&
            duracionMs > 0 &&
            video.posicionGuardadaMs > 0);
    final porcentaje = duracionMs > 0 && video.posicionGuardadaMs > 0
        ? (video.posicionGuardadaMs / duracionMs).clamp(0.0, 1.0)
        : video.porcentajeVisto;

    return Semantics(
      button: true,
      selected: esActual,
      label: video.nombreSinExtension,
      child: SizedBox(
        width: ancho,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: alPresionar,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: ancho,
                  height: altoMiniatura,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: ColoredBox(
                          color: ColoresApp.fondoTarjeta,
                          child: _ImagenMiniaturaCarrusel(video: video),
                        ),
                      ),
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(9),
                            color: esActual
                                ? Colors.black.withValues(alpha: 0.25)
                                : Colors.transparent,
                            border: Border.all(
                              color: esActual
                                  ? ColoresApp.acentoPrimario
                                  : Colors.white.withValues(alpha: 0.14),
                              width: esActual ? 1.6 : 0.8,
                            ),
                          ),
                        ),
                      ),
                      if (esActual)
                        Positioned(
                          top: 5,
                          left: 5,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: ColoresApp.acentoPrimario.withValues(
                                alpha: 0.92,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.equalizer_rounded,
                                    color: Colors.white,
                                    size: 10,
                                  ),
                                  SizedBox(width: 3),
                                  Text(
                                    'Ahora',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      else if (estaCompletado)
                        Positioned(
                          top: 5,
                          left: 5,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: ColoresApp.acentoVerde.withValues(
                                alpha: 0.92,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1.5,
                              ),
                              child: Icon(
                                Icons.check_rounded,
                                color: Colors.black,
                                size: 10,
                              ),
                            ),
                          ),
                        ),
                      if (duracionMs > 0)
                        Positioned(
                          bottom: tieneProgreso && !estaCompletado ? 5.5 : 4.5,
                          right: 5,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: ColoresApp.fondoPastillaTiempo,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4.5,
                                vertical: 1.5,
                              ),
                              child: Text(
                                ModeloVideo.formatearTiempo(duracionMs),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (tieneProgreso && !estaCompletado)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(9),
                            ),
                            child: LinearProgressIndicator(
                              value: math.max(0.03, porcentaje),
                              backgroundColor: Colors.black54,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                ColoresApp.barraProgreso,
                              ),
                              minHeight: 2.5,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  video.nombreSinExtension,
                  maxLines: maxLineasTitulo,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: esActual
                        ? Colors.white
                        : ColoresApp.textoPrincipal.withValues(alpha: 0.92),
                    fontSize: 11.5,
                    fontWeight: esActual ? FontWeight.bold : FontWeight.w500,
                    height: 1.2,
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

class _ImagenMiniaturaCarrusel extends StatelessWidget {
  final ModeloVideo video;

  const _ImagenMiniaturaCarrusel({required this.video});

  @override
  Widget build(BuildContext context) {
    final enMemoria = ServicioMiniaturasVideo.obtenerMiniaturaEnMemoria(video);
    if (enMemoria != null) {
      return Image.file(
        File(enMemoria),
        fit: BoxFit.cover,
        cacheWidth: 320,
        filterQuality: FilterQuality.medium,
        errorBuilder: (context, error, stackTrace) =>
            const _PlaceholderMiniaturaCarrusel(),
      );
    }

    return FutureBuilder<String?>(
      future: ServicioMiniaturasVideo.obtenerMiniatura(video),
      builder: (context, snapshot) {
        final rutaMiniatura = snapshot.data;
        if (rutaMiniatura == null) {
          return const _PlaceholderMiniaturaCarrusel();
        }
        return Image.file(
          File(rutaMiniatura),
          fit: BoxFit.cover,
          cacheWidth: 320,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stackTrace) =>
              const _PlaceholderMiniaturaCarrusel(),
        );
      },
    );
  }
}

class _PlaceholderMiniaturaCarrusel extends StatelessWidget {
  const _PlaceholderMiniaturaCarrusel();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(
        Icons.movie_outlined,
        color: ColoresApp.textoAtenuado,
        size: 24,
      ),
    );
  }
}
