import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../constantes/colores_app.dart';
import '../../modelos/modelo_video.dart';
import '../../servicios/servicio_duracion_video.dart';
import '../../servicios/servicio_miniaturas_video.dart';
import '../../servicios/servicio_preferencias.dart';
import '../../widgets/micro_interacciones.dart';
import '../../widgets/tarjeta_video.dart';
import '../pantalla_reproductor.dart';

/// Pestaña Inicio multimedia: Hero Showcase para continuar viendo + carriles
/// horizontales ordenados de Favoritos y Añadidos recientemente (60/120/144 FPS).
class PestanaRecientes extends StatefulWidget {
  final List<ModeloVideo> videosRecientes;
  final List<ModeloVideo> todosLosVideos;
  final VoidCallback alActualizar;

  const PestanaRecientes({
    super.key,
    required this.videosRecientes,
    this.todosLosVideos = const [],
    required this.alActualizar,
  });

  @override
  State<PestanaRecientes> createState() => PestanaRecientesState();
}

class PestanaRecientesState extends State<PestanaRecientes>
    with AutomaticKeepAliveClientMixin {
  final ScrollController _controladorScroll = ScrollController();

  List<ModeloVideo> _favoritos = const [];
  List<ModeloVideo> _anadidosRecientemente = const [];
  String? _ultimaRutaHero;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _recalcularSecciones(forzarRecientes: true);
    ServicioPreferencias.versionProgreso.addListener(_alCambiarProgresoGlobal);
  }

  @override
  void didUpdateWidget(covariant PestanaRecientes oldWidget) {
    super.didUpdateWidget(oldWidget);
    final cambioBiblioteca =
        !identical(oldWidget.todosLosVideos, widget.todosLosVideos) ||
        oldWidget.todosLosVideos.length != widget.todosLosVideos.length;
    final cambioRecientes =
        !identical(oldWidget.videosRecientes, widget.videosRecientes) ||
        oldWidget.videosRecientes.length != widget.videosRecientes.length;
    if (cambioBiblioteca || cambioRecientes) {
      _recalcularSecciones(forzarRecientes: cambioBiblioteca);
    }
  }

  @override
  void dispose() {
    ServicioPreferencias.versionProgreso.removeListener(
      _alCambiarProgresoGlobal,
    );
    _controladorScroll.dispose();
    super.dispose();
  }

  void _alCambiarProgresoGlobal() {
    if (!mounted) return;
    setState(() {
      _recalcularSecciones(forzarRecientes: false);
    });
  }

  void _recalcularSecciones({required bool forzarRecientes}) {
    final todos = widget.todosLosVideos;
    if (todos.isEmpty) {
      _favoritos = const [];
      _anadidosRecientemente = const [];
      _ultimaRutaHero = null;
      return;
    }

    _favoritos = todos.where((v) => v.esFavorito).take(12).toList(growable: false);

    final rutaHero = widget.videosRecientes.isNotEmpty
        ? widget.videosRecientes.first.ruta
        : null;
    if (!forzarRecientes &&
        rutaHero == _ultimaRutaHero &&
        _anadidosRecientemente.isNotEmpty) {
      return;
    }
    _ultimaRutaHero = rutaHero;

    // Selección parcial O(N) de los 10 más recientes sin ordenar toda la biblioteca.
    const maxRecientes = 10;
    final top = <ModeloVideo>[];
    for (final video in todos) {
      if (video.ruta == rutaHero) continue;
      final fecha = video.fechaModificacion;
      if (top.length < maxRecientes ||
          fecha.isAfter(top.last.fechaModificacion)) {
        var idx = top.length;
        while (idx > 0 && fecha.isAfter(top[idx - 1].fechaModificacion)) {
          idx--;
        }
        top.insert(idx, video);
        if (top.length > maxRecientes) {
          top.removeLast();
        }
      }
    }
    _anadidosRecientemente = top;
  }

  /// Desplaza suavemente la vista al inicio al tocar la pestaña activa.
  void irAlInicio() {
    if (_controladorScroll.hasClients && _controladorScroll.offset > 0) {
      unawaited(
        _controladorScroll.animateTo(
          0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  Future<void> _abrirVideo(
    ModeloVideo video,
    List<ModeloVideo> lista,
    int indice,
  ) async {
    unawaited(HapticFeedback.selectionClick());
    await PantallaReproductor.abrir(
      context,
      video,
      listaReproduccion: lista,
      indiceInicial: indice,
    );
    widget.alActualizar();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    Theme.of(context);
    final videosRecientes = widget.videosRecientes;
    final alActualizar = widget.alActualizar;

    if (videosRecientes.isEmpty && widget.todosLosVideos.isEmpty) {
      return Center(
        child: EntradaSuave(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        ColoresApp.acentoPrimario.withValues(alpha: 0.16),
                        ColoresApp.fondoTarjeta,
                      ],
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: ColoresApp.bordeElevado,
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    Icons.movie_filter_outlined,
                    color: ColoresApp.acentoSecundario,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Sin videos en progreso',
                  style: TextStyle(
                    color: ColoresApp.textoPrincipal,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.1,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Cuando comiences a ver una película o serie, aparecerá aquí con acceso rápido para continuar donde la dejaste.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ColoresApp.textoSecundario,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final videoHero = videosRecientes.isNotEmpty ? videosRecientes.first : null;
    final otrosEnProgreso = videosRecientes.length > 1
        ? videosRecientes.sublist(1)
        : const <ModeloVideo>[];

    return Scrollbar(
      controller: _controladorScroll,
      interactive: true,
      radius: const Radius.circular(6),
      thickness: 4,
      child: CustomScrollView(
        controller: _controladorScroll,
        cacheExtent: 550,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          // 1. HERO SHOWCASE O BANNER COMPACTO DE INICIO
          SliverPadding(
            padding: const EdgeInsets.only(top: 12),
            sliver: SliverToBoxAdapter(
              child: videoHero != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _EncabezadoSeccionInicio(
                          titulo: 'Seguir viendo',
                          colorBarra: ColoresApp.acentoPrimario,
                          etiquetaDerecha: videoHero.carpetaContenedora.isNotEmpty
                              ? _PastillaCarpetaHero(
                                  nombreCarpeta: videoHero.carpetaContenedora,
                                )
                              : null,
                        ),
                        const SizedBox(height: 10),
                        RepaintBoundary(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: EntradaSuave(
                              child: EfectoPresionSuave(
                                escalaPresionado: 0.982,
                                child: _construirHeroCard(context, videoHero),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      child: _BannerSinProgreso(),
                    ),
            ),
          ),

          // 2. OTROS VIDEOS EN PROGRESO
          if (otrosEnProgreso.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 22, bottom: 6),
                child: _EncabezadoSeccionInicio(
                  titulo: 'También en progreso',
                  colorBarra: ColoresApp.acentoAmbar,
                  contador: otrosEnProgreso.length,
                ),
              ),
            ),
            SliverFixedExtentList(
              itemExtent: 86,
              delegate: SliverChildBuilderDelegate(
                (context, idx) {
                  final index = idx + 1;
                  final video = otrosEnProgreso[idx];
                  return TarjetaVideo(
                    key: ValueKey('prog_${video.ruta}'),
                    video: video,
                    alPresionar: () =>
                        _abrirVideo(video, videosRecientes, index),
                    alReiniciarProgreso: alActualizar,
                    alAlternarFavorito: alActualizar,
                    alActualizar: alActualizar,
                  );
                },
                childCount: otrosEnProgreso.length,
              ),
            ),
          ],

          // 3. CARRIL HORIZONTAL: TUS FAVORITOS
          if (_favoritos.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 22, bottom: 10),
                child: _EncabezadoSeccionInicio(
                  titulo: 'Favoritos',
                  colorBarra: ColoresApp.acentoFavorito,
                  contador: _favoritos.length,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 158,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  cacheExtent: 420,
                  itemCount: _favoritos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final video = _favoritos[index];
                    return _TarjetaCarrilHorizontal(
                      key: ValueKey('fav_${video.ruta}'),
                      video: video,
                      alPresionar: () => _abrirVideo(video, _favoritos, index),
                    );
                  },
                ),
              ),
            ),
          ],

          // 4. CARRIL HORIZONTAL: AÑADIDOS RECIENTEMENTE
          if (_anadidosRecientemente.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 22, bottom: 10),
                child: _EncabezadoSeccionInicio(
                  titulo: 'Añadidos recientemente',
                  colorBarra: ColoresApp.acentoSecundario,
                  contador: _anadidosRecientemente.length,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 158,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  cacheExtent: 420,
                  itemCount: _anadidosRecientemente.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final video = _anadidosRecientemente[index];
                    return _TarjetaCarrilHorizontal(
                      key: ValueKey('new_${video.ruta}'),
                      video: video,
                      alPresionar: () => _abrirVideo(
                        video,
                        _anadidosRecientemente,
                        index,
                      ),
                    );
                  },
                ),
              ),
            ),
          ],

          SliverToBoxAdapter(
            child: SizedBox(height: 88 + MediaQuery.paddingOf(context).bottom),
          ),
        ],
      ),
    );
  }

  /// Tarjeta Hero destacada 16:9 con miniatura HD, gradiente Nocturne y barra Índigo-Cian.
  Widget _construirHeroCard(BuildContext context, ModeloVideo video) {
    final porcentaje = video.porcentajeVisto;
    final porcentajeEntero = (porcentaje * 100).round().clamp(1, 99);
    final restanteMs = video.duracionTotalMs - video.posicionGuardadaMs;
    final minutosRestantes = restanteMs > 0 ? (restanteMs / 60000).ceil() : 0;

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: ColoresApp.bordeElevado, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.36),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.hardEdge,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Fondo con miniatura HD nítida (640p preservando relación de aspecto real)
            _construirFondoHero(video),

            // Gradiente cinemático limpio
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.14),
                    Colors.transparent,
                    ColoresApp.fondoPrincipal.withValues(alpha: 0.62),
                    ColoresApp.fondoPrincipal.withValues(alpha: 0.96),
                  ],
                  stops: const [0.0, 0.40, 0.72, 1.0],
                ),
              ),
            ),

            // Pastilla superior derecha con marca de tiempo exacta
            if (video.duracionTotalMs > 0)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.5,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: ColoresApp.fondoPastillaTiempo,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: ColoresApp.bordeElevado,
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    '${video.tiempoGuardadoLegible} / ${video.duracionTotalLegible}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),

            // Botón central refinado con gradiente Ámbar Dorado y contraste oscuro
            Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      ColoresApp.acentoSecundario,
                      ColoresApp.acentoPrimario,
                    ],
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: ColoresApp.acentoPrimario.withValues(alpha: 0.34),
                      blurRadius: 10,
                      spreadRadius: 0.5,
                    ),
                  ],
                ),
                child: Icon(
                  Icons.play_arrow_rounded,
                  color: ColoresApp.textoSobreAcento,
                  size: 34,
                ),
              ),
            ),

            // Información inferior
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: ColoresApp.acentoPrimario.withValues(
                            alpha: 0.24,
                          ),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: ColoresApp.acentoSecundario.withValues(
                              alpha: 0.65,
                            ),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.play_circle_fill_rounded,
                              color: ColoresApp.acentoSecundario,
                              size: 11,
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              'CONTINUAR',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        minutosRestantes > 0
                            ? 'Faltan $minutosRestantes min'
                            : '${video.tiempoGuardadoLegible} / ${video.duracionTotalLegible}',
                        style: TextStyle(
                          color: ColoresApp.acentoAmbar,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '$porcentajeEntero%',
                        style: const TextStyle(
                          color: ColoresApp.textoSecundario,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    video.nombreSinExtension,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.1,
                    ),
                  ),
                ],
              ),
            ),

            // Barra de línea de tiempo con gradiente Índigo -> Cian Polar
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 4,
              child: ColoredBox(
                color: Colors.white.withValues(alpha: 0.14),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: porcentaje.clamp(0.0, 1.0),
                    heightFactor: 1.0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            ColoresApp.acentoPrimario,
                            ColoresApp.acentoAmbar,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Todo el Hero es clickeable con efecto ripple sutil
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _abrirVideo(video, widget.videosRecientes, 0),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirFondoHero(ModeloVideo video) {
    final enMemoria = ServicioMiniaturasVideo.obtenerMiniaturaEnMemoria(video);
    if (enMemoria != null) {
      return Image.file(
        File(enMemoria),
        fit: BoxFit.cover,
        cacheWidth: 640,
        filterQuality: FilterQuality.low,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _fallbackHero(),
      );
    }

    return FutureBuilder<String?>(
      future: ServicioMiniaturasVideo.obtenerMiniatura(video),
      builder: (context, snapshot) {
        final rutaMiniatura = snapshot.data;
        if (rutaMiniatura == null) {
          return _fallbackHero();
        }
        return Image.file(
          File(rutaMiniatura),
          fit: BoxFit.cover,
          cacheWidth: 640,
          filterQuality: FilterQuality.low,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) => _fallbackHero(),
        );
      },
    );
  }

  Widget _fallbackHero() {
    return Container(
      color: ColoresApp.fondoTarjeta,
      child: const Center(
        child: Icon(
          Icons.movie_filter_rounded,
          color: ColoresApp.textoAtenuado,
          size: 48,
        ),
      ),
    );
  }
}

/// Encabezado limpio y consistente para cada sección de la pestaña Inicio.
class _EncabezadoSeccionInicio extends StatelessWidget {
  final String titulo;
  final Color colorBarra;
  final int? contador;
  final Widget? etiquetaDerecha;

  const _EncabezadoSeccionInicio({
    required this.titulo,
    required this.colorBarra,
    this.contador,
    this.etiquetaDerecha,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Container(
            width: 3.5,
            height: 15,
            decoration: BoxDecoration(
              color: colorBarra,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            titulo,
            style: const TextStyle(
              color: ColoresApp.textoPrincipal,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.15,
            ),
          ),
          const Spacer(),
          if (etiquetaDerecha != null)
            etiquetaDerecha!
          else if (contador != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: ColoresApp.fondoTarjeta,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: ColoresApp.bordeSutil, width: 1),
              ),
              child: Text(
                '$contador',
                style: const TextStyle(
                  color: ColoresApp.textoSecundario,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PastillaCarpetaHero extends StatelessWidget {
  final String nombreCarpeta;

  const _PastillaCarpetaHero({required this.nombreCarpeta});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: ColoresApp.fondoTarjeta,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: ColoresApp.bordeSutil, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.folder_outlined,
            color: ColoresApp.acentoAmbar,
            size: 12,
          ),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Text(
              nombreCarpeta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: ColoresApp.textoSecundario,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner sutil cuando no hay videos a medias pero sí existe contenido en la biblioteca.
class _BannerSinProgreso extends StatelessWidget {
  const _BannerSinProgreso();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ColoresApp.acentoPrimario.withValues(alpha: 0.14),
            ColoresApp.fondoTarjeta,
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ColoresApp.bordeAcento, width: 1),
      ),
      child: Row(
        children: [
          Icon(
            Icons.play_circle_outline_rounded,
            color: ColoresApp.acentoSecundario,
            size: 26,
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Listo para tu próxima sesión',
                  style: TextStyle(
                    color: ColoresApp.textoPrincipal,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Los videos que dejes a medias aparecerán aquí para continuarlos al instante.',
                  style: TextStyle(
                    color: ColoresApp.textoSecundario,
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta compacta 16:9 para los carriles horizontales de Favoritos y Añadidos recientemente.
class _TarjetaCarrilHorizontal extends StatelessWidget {
  final ModeloVideo video;
  final VoidCallback alPresionar;

  const _TarjetaCarrilHorizontal({
    super.key,
    required this.video,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    final duracionMemoria = ServicioDuracionVideo.obtenerDuracionEnMemoria(
      video,
    );
    final duracionMs = duracionMemoria ?? video.duracionTotalMs;
    final textoDuracion = ModeloVideo.formatearTiempo(duracionMs);

    return SizedBox(
      width: 176,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ColoresApp.fondoTarjeta,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ColoresApp.bordeSutil, width: 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: alPresionar,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 99,
                width: double.infinity,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(11),
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _MiniaturaCarril(video: video),
                      if (video.esFavorito)
                        const Positioned(
                          top: 6,
                          right: 6,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: ColoresApp.fondoPastillaTiempo,
                              shape: BoxShape.circle,
                            ),
                            child: Padding(
                              padding: EdgeInsets.all(3),
                              child: Icon(
                                Icons.star_rounded,
                                color: ColoresApp.acentoFavorito,
                                size: 12,
                              ),
                            ),
                          ),
                        ),
                      if (duracionMs > 0)
                        Positioned(
                          bottom: 6,
                          right: 6,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: ColoresApp.fondoPastillaTiempo,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              child: Text(
                                textoDuracion,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (video.tieneProgreso && !video.estaCompletado)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: 2.5,
                          child: ColoredBox(
                            color: Colors.black54,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: video.porcentajeVisto.clamp(
                                  0.0,
                                  1.0,
                                ),
                                heightFactor: 1.0,
                                child: ColoredBox(
                                  color: ColoresApp.acentoPrimario,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(9, 7, 9, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.nombreSinExtension,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ColoresApp.textoPrincipal,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      video.carpetaContenedora.isNotEmpty
                          ? video.carpetaContenedora
                          : (duracionMs > 0 ? textoDuracion : 'Video'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ColoresApp.textoSecundario,
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniaturaCarril extends StatelessWidget {
  final ModeloVideo video;

  const _MiniaturaCarril({required this.video});

  @override
  Widget build(BuildContext context) {
    final enMemoria = ServicioMiniaturasVideo.obtenerMiniaturaEnMemoria(video);
    if (enMemoria != null) {
      return Image.file(
        File(enMemoria),
        fit: BoxFit.cover,
        cacheWidth: 320,
        cacheHeight: 180,
        filterQuality: FilterQuality.low,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }

    return FutureBuilder<String?>(
      future: ServicioMiniaturasVideo.obtenerMiniatura(video),
      builder: (context, snapshot) {
        final ruta = snapshot.data;
        if (ruta == null) return _placeholder();
        return Image.file(
          File(ruta),
          fit: BoxFit.cover,
          cacheWidth: 320,
          cacheHeight: 180,
          filterQuality: FilterQuality.low,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => _placeholder(),
        );
      },
    );
  }

  Widget _placeholder() {
    return const ColoredBox(
      color: ColoresApp.fondoSecundario,
      child: Center(
        child: Icon(
          Icons.movie_outlined,
          color: ColoresApp.textoAtenuado,
          size: 26,
        ),
      ),
    );
  }
}
