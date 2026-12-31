import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../constantes/colores_app.dart';
import '../../modelos/modelo_carpeta_video.dart';
import '../../modelos/modelo_video.dart';
import '../../pantallas/pantalla_reproductor.dart';
import '../../servicios/servicio_miniaturas_video.dart';
import '../../widgets/dialogos_gestor_archivos.dart';
import '../../widgets/micro_interacciones.dart';
import 'modelo_video_compartido.dart';
import 'selector_carpeta_destino.dart';
import 'servicio_bandeja_telegram.dart';

/// Apartado dedicado para organizar videos descargados desde Telegram
/// (`/Movies/Telegram`, `/Download/Telegram`, etc.): previsualizar, reproducir,
/// renombrar, mover individualmente o en lote sin dejar duplicados y eliminar.
class PantallaBandejaTelegram extends StatefulWidget {
  final List<ModeloCarpetaVideo> carpetasBiblioteca;
  final VoidCallback? alCambiarBiblioteca;

  const PantallaBandejaTelegram({
    super.key,
    required this.carpetasBiblioteca,
    this.alCambiarBiblioteca,
  });

  static Future<void> abrir(
    BuildContext context, {
    required List<ModeloCarpetaVideo> carpetasBiblioteca,
    VoidCallback? alCambiarBiblioteca,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PantallaBandejaTelegram(
          carpetasBiblioteca: carpetasBiblioteca,
          alCambiarBiblioteca: alCambiarBiblioteca,
        ),
      ),
    );
  }

  @override
  State<PantallaBandejaTelegram> createState() =>
      _PantallaBandejaTelegramState();
}

class _PantallaBandejaTelegramState extends State<PantallaBandejaTelegram> {
  static const Color _cianTelegram = Color(0xFF38BDF8);

  final Set<String> _rutasSeleccionadas = <String>{};
  late final Set<String> _rutasNuevasEnSesion;
  bool _operacionEnCurso = false;

  bool get _modoSeleccion => _rutasSeleccionadas.isNotEmpty;

  @override
  void initState() {
    super.initState();
    // Conservar visualmente qué videos eran nuevos durante esta visita
    _rutasNuevasEnSesion = Set<String>.from(
      ServicioBandejaTelegram.estadoNotifier.value.rutasNuevas,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_refrescarYMarcarVistos());
    });
  }

  Future<void> _refrescarYMarcarVistos() async {
    final estado = await ServicioBandejaTelegram.escanearBandeja(
      silencioso: false,
    );
    if (!mounted) return;
    if (estado.rutasNuevas.isNotEmpty) {
      setState(() {
        _rutasNuevasEnSesion.addAll(estado.rutasNuevas);
      });
    }
    await ServicioBandejaTelegram.marcarActualesComoVistos();
  }

  void _alternarSeleccion(String ruta) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      if (!_rutasSeleccionadas.remove(ruta)) {
        _rutasSeleccionadas.add(ruta);
      }
    });
  }

  void _seleccionarTodos(List<ModeloVideo> videos) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      if (_rutasSeleccionadas.length == videos.length) {
        _rutasSeleccionadas.clear();
      } else {
        _rutasSeleccionadas
          ..clear()
          ..addAll(videos.map((v) => v.ruta));
      }
    });
  }

  void _limpiarSeleccion() {
    if (_rutasSeleccionadas.isEmpty) return;
    setState(() => _rutasSeleccionadas.clear());
  }

  Future<void> _reproducirVideo(
    ModeloVideo video,
    List<ModeloVideo> lista,
  ) async {
    final idx = lista.indexWhere((v) => v.ruta == video.ruta);
    await PantallaReproductor.abrir(
      context,
      video,
      listaReproduccion: lista,
      indiceInicial: idx >= 0 ? idx : 0,
    );
    if (mounted) {
      widget.alCambiarBiblioteca?.call();
    }
  }

  Future<void> _moverVideos(List<ModeloVideo> videosAMover) async {
    if (videosAMover.isEmpty || _operacionEnCurso) return;

    final tienePermiso = await DialogosGestorArchivos.verificarPermisoEscritura(
      context,
    );
    if (!mounted || !tienePermiso) return;

    final esUnico = videosAMover.length == 1;
    final seleccion = await ModalSeleccionarCarpetaDestino.mostrar(
      context,
      titulo: esUnico
          ? 'Mover video'
          : 'Mover ${videosAMover.length} videos',
      subtitulo: esUnico
          ? videosAMover.first.nombre
          : 'Se moverán al instante sin dejar duplicados',
      carpetasBiblioteca: widget.carpetasBiblioteca,
      nombreInicialUnico: esUnico ? videosAMover.first.nombreSinExtension : null,
      extensionUnico: esUnico ? p.extension(videosAMover.first.ruta) : null,
    );
    if (!mounted || seleccion == null) return;

    setState(() => _operacionEnCurso = true);
    final resultado = await ServicioBandejaTelegram.moverVideosACarpeta(
      videos: videosAMover,
      directorioDestino: seleccion.rutaDestino,
      nuevoNombreSinExtParaUnico: seleccion.nuevoNombreSinExtension,
    );
    if (!mounted) return;

    setState(() {
      _operacionEnCurso = false;
      for (final v in videosAMover) {
        _rutasSeleccionadas.remove(v.ruta);
      }
    });

    if (resultado.exito) {
      unawaited(HapticFeedback.lightImpact());
      widget.alCambiarBiblioteca?.call();
    }
    DialogosGestorArchivos.mostrarAviso(
      context,
      resultado.mensaje,
      esError: !resultado.exito,
    );
  }

  Future<void> _confirmarYEliminar(List<ModeloVideo> videosAEliminar) async {
    if (videosAEliminar.isEmpty || _operacionEnCurso) return;

    final tienePermiso = await DialogosGestorArchivos.verificarPermisoEscritura(
      context,
    );
    if (!mounted || !tienePermiso) return;

    final cantidad = videosAEliminar.length;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ColoresApp.fondoTarjetaElevada,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: ColoresApp.bordeElevado),
        ),
        title: Row(
          children: [
            const Icon(
              Icons.delete_outline_rounded,
              color: ColoresApp.acentoError,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                cantidad == 1
                    ? '¿Eliminar video?'
                    : '¿Eliminar $cantidad videos?',
                style: const TextStyle(
                  color: ColoresApp.textoPrincipal,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          cantidad == 1
              ? 'Se borrará "${videosAEliminar.first.nombre}" del almacenamiento de forma permanente.'
              : 'Se borrarán $cantidad archivos de Telegram del almacenamiento de forma permanente.',
          style: const TextStyle(
            color: ColoresApp.textoSecundario,
            fontSize: 13.5,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: ColoresApp.textoSecundario),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ColoresApp.acentoError,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Eliminar',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    setState(() => _operacionEnCurso = true);
    final resultado = await ServicioBandejaTelegram.eliminarVideos(
      videosAEliminar,
    );
    if (!mounted) return;

    setState(() {
      _operacionEnCurso = false;
      for (final v in videosAEliminar) {
        _rutasSeleccionadas.remove(v.ruta);
      }
    });

    if (resultado.exito) {
      unawaited(HapticFeedback.lightImpact());
      widget.alCambiarBiblioteca?.call();
    }
    DialogosGestorArchivos.mostrarAviso(
      context,
      resultado.mensaje,
      esError: !resultado.exito,
    );
  }

  String _formatearFechaRelativa(DateTime fecha) {
    final ahora = DateTime.now();
    final diff = ahora.difference(fecha);
    if (diff.inMinutes < 2) return 'Ahora';
    if (diff.inHours < 1) return 'Hace ${diff.inMinutes} min';
    if (diff.inDays == 0 && fecha.day == ahora.day) return 'Hoy';
    if (diff.inDays <= 1) return 'Ayer';
    if (diff.inDays < 7) return 'Hace ${diff.inDays} d';
    final d = fecha.day.toString().padLeft(2, '0');
    final m = fecha.month.toString().padLeft(2, '0');
    return '$d/$m/${fecha.year}';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_modoSeleccion,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _modoSeleccion) {
          _limpiarSeleccion();
        }
      },
      child: ValueListenableBuilder<EstadoBandejaTelegram>(
        valueListenable: ServicioBandejaTelegram.estadoNotifier,
        builder: (context, estado, _) {
          final videos = estado.videos;
          final seleccionados = videos
              .where((v) => _rutasSeleccionadas.contains(v.ruta))
              .toList(growable: false);

          return Scaffold(
            backgroundColor: ColoresApp.fondoPrincipal,
            appBar: AppBar(
              backgroundColor: ColoresApp.fondoPrincipal,
              leading: IconButton(
                icon: Icon(
                  _modoSeleccion
                      ? Icons.close_rounded
                      : Icons.arrow_back_rounded,
                ),
                onPressed: _modoSeleccion
                    ? _limpiarSeleccion
                    : () => Navigator.of(context).pop(),
              ),
              title: _modoSeleccion
                  ? Text(
                      '${seleccionados.length} ${seleccionados.length == 1 ? 'seleccionado' : 'seleccionados'}',
                      style: const TextStyle(
                        color: ColoresApp.textoPrincipal,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Transform.rotate(
                              angle: -0.45,
                              child: const Icon(
                                Icons.send_rounded,
                                size: 17,
                                color: _cianTelegram,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Bandeja de Telegram',
                              style: TextStyle(
                                color: ColoresApp.textoPrincipal,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Text(
                          videos.isEmpty
                              ? 'Sin videos pendientes'
                              : '${videos.length} ${videos.length == 1 ? 'pendiente' : 'pendientes'} · ${estado.tamanoTotalLegible}',
                          style: const TextStyle(
                            color: ColoresApp.textoSecundario,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
              actions: [
                if (videos.isNotEmpty)
                  TextButton(
                    onPressed: () => _seleccionarTodos(videos),
                    style: TextButton.styleFrom(
                      foregroundColor: _cianTelegram,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Text(
                      _rutasSeleccionadas.length == videos.length
                          ? 'Ninguno'
                          : 'Todos',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (!_modoSeleccion)
                  IconButton(
                    icon: estado.estaEscaneando
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                _cianTelegram,
                              ),
                            ),
                          )
                        : const Icon(Icons.refresh_rounded, size: 21),
                    color: ColoresApp.textoSecundario,
                    tooltip: 'Buscar nuevos videos de Telegram',
                    onPressed: estado.estaEscaneando
                        ? null
                        : () {
                            unawaited(HapticFeedback.selectionClick());
                            unawaited(_refrescarYMarcarVistos());
                          },
                  ),
              ],
            ),
            body: Stack(
              children: [
                if (videos.isEmpty && !estado.estaEscaneando)
                  const _EstadoVacioTelegram()
                else
                  RefreshIndicator(
                    color: _cianTelegram,
                    backgroundColor: ColoresApp.fondoTarjeta,
                    onRefresh: _refrescarYMarcarVistos,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        _modoSeleccion ? 104 : 28,
                      ),
                      itemCount: videos.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return const _BannerConsejoTelegram();
                        }
                        final video = videos[index - 1];
                        final seleccionado = _rutasSeleccionadas.contains(
                          video.ruta,
                        );
                        final esNuevo = _rutasNuevasEnSesion.contains(
                          video.ruta,
                        );

                        return RepaintBoundary(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _TarjetaVideoTelegram(
                              key: ValueKey(video.ruta),
                              video: video,
                              origenCorto:
                                  ServicioBandejaTelegram.etiquetaOrigenTelegram(
                                    video.ruta,
                                  ),
                              fechaRelativa: _formatearFechaRelativa(
                                video.fechaModificacion,
                              ),
                              esNuevo: esNuevo,
                              modoSeleccion: _modoSeleccion,
                              seleccionado: seleccionado,
                              alTocar: () {
                                if (_modoSeleccion) {
                                  _alternarSeleccion(video.ruta);
                                } else {
                                  unawaited(_reproducirVideo(video, videos));
                                }
                              },
                              alMantenerPresionado: () =>
                                  _alternarSeleccion(video.ruta),
                              alMoverRapido: () => _moverVideos([video]),
                              alEliminarRapido: () =>
                                  _confirmarYEliminar([video]),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                // Barra inferior flotante para acciones en lote
                AnimatedPositioned(
                  duration: duracionAnimacionSegura(
                    context,
                    const Duration(milliseconds: 220),
                  ),
                  curve: Curves.easeOutCubic,
                  left: 16,
                  right: 16,
                  bottom: _modoSeleccion
                      ? 16 + MediaQuery.paddingOf(context).bottom
                      : -110,
                  child: AnimatedOpacity(
                    duration: duracionAnimacionSegura(
                      context,
                      const Duration(milliseconds: 180),
                    ),
                    opacity: _modoSeleccion ? 1.0 : 0.0,
                    child: IgnorePointer(
                      ignoring: !_modoSeleccion,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: ColoresApp.fondoTarjetaElevada,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: ColoresApp.bordeElevado,
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.48),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: EfectoPresionSuave(
                                escalaPresionado: 0.97,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: ColoresApp.acentoPrimario,
                                    foregroundColor:
                                        ColoresApp.textoSobreAcento,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 13,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: _operacionEnCurso
                                      ? null
                                      : () => _moverVideos(seleccionados),
                                  icon: const Icon(
                                    Icons.drive_file_move_rounded,
                                    size: 19,
                                  ),
                                  label: Text(
                                    'Mover ${seleccionados.length} a carpeta...',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Eliminar seleccionados',
                              style: IconButton.styleFrom(
                                backgroundColor: ColoresApp.acentoError
                                    .withValues(alpha: 0.14),
                                foregroundColor: ColoresApp.acentoError,
                                padding: const EdgeInsets.all(12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: ColoresApp.acentoError.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                ),
                              ),
                              onPressed: _operacionEnCurso
                                  ? null
                                  : () => _confirmarYEliminar(seleccionados),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 21,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                if (_operacionEnCurso)
                  Positioned.fill(
                    child: ColoredBox(
                      color: Colors.black.withValues(alpha: 0.48),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            color: ColoresApp.fondoTarjetaElevada,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: ColoresApp.bordeElevado),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    ColoresApp.acentoPrimario,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              const Text(
                                'Organizando archivos...',
                                style: TextStyle(
                                  color: ColoresApp.textoPrincipal,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BannerConsejoTelegram extends StatelessWidget {
  const _BannerConsejoTelegram();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFF38BDF8).withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.24),
        ),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.auto_awesome_rounded,
            size: 18,
            color: Color(0xFF7DD3FC),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Toca un video para verlo o mantén presionado para mover varios a la vez. También puedes usar Compartir → Reproductor MP4 directo desde Telegram.',
              style: TextStyle(
                color: ColoresApp.textoSecundario,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EstadoVacioTelegram extends StatelessWidget {
  const _EstadoVacioTelegram();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF38BDF8).withValues(alpha: 0.12),
                border: Border.all(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.30),
                ),
              ),
              child: Center(
                child: Transform.rotate(
                  angle: -0.45,
                  child: const Icon(
                    Icons.send_rounded,
                    size: 32,
                    color: Color(0xFF7DD3FC),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Tu bandeja de Telegram está al día',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: ColoresApp.textoPrincipal,
                fontSize: 17.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Cuando guardes videos desde Telegram aparecerán aquí para moverlos con 1 toque. O aún más rápido: en Telegram pulsa Compartir → Reproductor MP4.',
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
    );
  }
}

class _TarjetaVideoTelegram extends StatefulWidget {
  final ModeloVideo video;
  final String origenCorto;
  final String fechaRelativa;
  final bool esNuevo;
  final bool modoSeleccion;
  final bool seleccionado;
  final VoidCallback alTocar;
  final VoidCallback alMantenerPresionado;
  final VoidCallback alMoverRapido;
  final VoidCallback alEliminarRapido;

  const _TarjetaVideoTelegram({
    super.key,
    required this.video,
    required this.origenCorto,
    required this.fechaRelativa,
    required this.esNuevo,
    required this.modoSeleccion,
    required this.seleccionado,
    required this.alTocar,
    required this.alMantenerPresionado,
    required this.alMoverRapido,
    required this.alEliminarRapido,
  });

  @override
  State<_TarjetaVideoTelegram> createState() => _TarjetaVideoTelegramState();
}

class _TarjetaVideoTelegramState extends State<_TarjetaVideoTelegram> {
  String? _rutaMiniatura;

  @override
  void initState() {
    super.initState();
    _rutaMiniatura = ServicioMiniaturasVideo.obtenerMiniaturaEnMemoria(
      widget.video,
    );
    if (_rutaMiniatura == null) {
      unawaited(_cargarMiniatura());
    }
  }

  Future<void> _cargarMiniatura() async {
    final ruta = await ServicioMiniaturasVideo.obtenerMiniatura(widget.video);
    if (!mounted || ruta == null) return;
    setState(() => _rutaMiniatura = ruta);
  }

  @override
  Widget build(BuildContext context) {
    const cianTelegram = Color(0xFF38BDF8);
    final video = widget.video;

    return Material(
      color: widget.seleccionado
          ? ColoresApp.acentoPrimario.withValues(alpha: 0.14)
          : ColoresApp.fondoTarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: widget.seleccionado
              ? ColoresApp.acentoSecundario
              : widget.esNuevo
              ? cianTelegram.withValues(alpha: 0.35)
              : ColoresApp.bordeSutil,
          width: widget.seleccionado ? 1.3 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.alTocar,
        onLongPress: widget.alMantenerPresionado,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              // Miniatura 16:9 con pastilla de duración y check de selección
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: SizedBox(
                  width: 104,
                  height: 58.5,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_rutaMiniatura != null)
                        Image.file(
                          File(_rutaMiniatura!),
                          fit: BoxFit.cover,
                          cacheWidth: 260,
                          cacheHeight: 146,
                          errorBuilder: (_, _, _) => const _PlaceholderMiniatura(),
                        )
                      else
                        const _PlaceholderMiniatura(),
                      if (video.duracionTotalMs > 0)
                        Positioned(
                          right: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4.5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: ColoresApp.fondoPastillaTiempo,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              video.duracionTotalLegible,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      if (widget.esNuevo && !widget.modoSeleccion)
                        Positioned(
                          left: 4,
                          top: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: cianTelegram,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'NUEVO',
                              style: TextStyle(
                                color: Color(0xFF04131C),
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),
                      if (widget.modoSeleccion)
                        Positioned(
                          left: 5,
                          top: 5,
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: widget.seleccionado
                                  ? ColoresApp.acentoPrimario
                                  : Colors.black.withValues(alpha: 0.55),
                              border: Border.all(
                                color: widget.seleccionado
                                    ? ColoresApp.acentoSecundario
                                    : Colors.white70,
                                width: 1.5,
                              ),
                            ),
                            child: widget.seleccionado
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 14,
                                    color: ColoresApp.textoSobreAcento,
                                  )
                                : null,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 11),

              // Título y metadatos limpios
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.nombreSinExtension,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ColoresApp.textoPrincipal,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${video.tamanoLegible}  •  ${widget.fechaRelativa}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ColoresApp.textoSecundario,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.origenCorto,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ColoresApp.textoAtenuado,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),

              // Botón rápido "Mover" + menú discreto (solo fuera de multi-selección)
              if (!widget.modoSeleccion) ...[
                const SizedBox(width: 6),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EfectoPresionSuave(
                      escalaPresionado: 0.92,
                      child: Material(
                        color: ColoresApp.acentoPrimario.withValues(
                          alpha: 0.16,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                            color: ColoresApp.acentoSecundario.withValues(
                              alpha: 0.42,
                            ),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: widget.alMoverRapido,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.drive_file_move_rounded,
                                  size: 15,
                                  color: ColoresApp.acentoSecundario,
                                ),
                                const SizedBox(width: 4),
                                const Text(
                                  'Mover',
                                  style: TextStyle(
                                    color: ColoresApp.textoPrincipal,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    InkWell(
                      onTap: widget.alEliminarRapido,
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          size: 17,
                          color: ColoresApp.textoAtenuado,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceholderMiniatura extends StatelessWidget {
  const _PlaceholderMiniatura();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: ColoresApp.fondoTarjetaElevada,
      child: Center(
        child: Icon(
          Icons.movie_outlined,
          color: ColoresApp.textoAtenuado,
          size: 24,
        ),
      ),
    );
  }
}
