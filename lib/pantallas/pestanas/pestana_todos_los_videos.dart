import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../constantes/colores_app.dart';
import '../../modelos/modelo_orden_videos.dart';
import '../../modelos/modelo_video.dart';
import '../../servicios/servicio_gestor_archivos.dart';
import '../../servicios/servicio_preferencias.dart';
import '../../widgets/barra_indice_alfabetico.dart';
import '../../widgets/dialogos_gestor_archivos.dart';
import '../../widgets/micro_interacciones.dart';
import '../../widgets/modal_orden_videos.dart';
import '../../widgets/tarjeta_video.dart';
import '../pantalla_reproductor.dart';

enum FiltroCategoria {
  todos('Todos', Icons.apps_rounded),
  favoritos('Favoritos', Icons.star_rounded),
  enProgreso('En progreso', Icons.timelapse_rounded),
  completados('Completados', Icons.check_circle_rounded),
  noVistos('No vistos', Icons.fiber_new_rounded);

  final String etiqueta;
  final IconData icono;
  const FiltroCategoria(this.etiqueta, this.icono);
}

/// Pestaña que lista todos los videos encontrados en el dispositivo con buscador
/// animado, chips vectoriales con conteo en tiempo real, selector de vista y ordenación.
class PestanaTodosLosVideos extends StatefulWidget {
  final List<ModeloVideo> videos;
  final Future<void> Function() alRefrescar;
  final VoidCallback alActualizar;
  final VoidCallback? alIrACarpetas;

  const PestanaTodosLosVideos({
    super.key,
    required this.videos,
    required this.alRefrescar,
    required this.alActualizar,
    this.alIrACarpetas,
  });

  @override
  State<PestanaTodosLosVideos> createState() => PestanaTodosLosVideosState();
}

class PestanaTodosLosVideosState extends State<PestanaTodosLosVideos>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _controladorBusqueda = TextEditingController();
  final FocusNode _focoBusqueda = FocusNode();
  final ScrollController _controladorScrollLista = ScrollController();
  final ScrollController _controladorScrollCuadricula = ScrollController();
  Timer? _temporizadorBusqueda;
  String _filtroTexto = '';
  bool _buscadorEnfocado = false;
  CriterioOrdenVideos _criterioOrden =
      ServicioPreferencias.criterioOrdenNotifier.value;
  FiltroCategoria _filtroCategoria = FiltroCategoria.todos;
  bool _modoCuadricula = false;
  final Set<String> _rutasSeleccionadas = {};
  late List<ModeloVideo> _videosVisibles;
  Map<FiltroCategoria, int> _conteosCategorias = const {};

  bool get _enModoSeleccion => _rutasSeleccionadas.isNotEmpty;

  /// Cancela el modo de selección múltiple si está activo (usado por botón Atrás).
  bool cancelarSeleccionSiActiva() {
    if (!_enModoSeleccion) return false;
    setState(() {
      _rutasSeleccionadas.clear();
    });
    return true;
  }

  void _alternarSeleccionVideo(String ruta) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      if (!_rutasSeleccionadas.remove(ruta)) {
        _rutasSeleccionadas.add(ruta);
      }
    });
  }

  void _cortarSeleccionados() {
    if (_rutasSeleccionadas.isEmpty) return;
    unawaited(HapticFeedback.selectionClick());
    final cantidad = _rutasSeleccionadas.length;
    ServicioGestorArchivos.cortarVideos(_rutasSeleccionadas);
    setState(() {
      _rutasSeleccionadas.clear();
    });
    DialogosGestorArchivos.mostrarAviso(
      context,
      cantidad == 1
          ? 'Video cortado. Ve a Carpetas para pegarlo.'
          : '$cantidad videos cortados. Ve a Carpetas para pegarlos.',
    );
  }

  void _copiarSeleccionados() {
    if (_rutasSeleccionadas.isEmpty) return;
    unawaited(HapticFeedback.selectionClick());
    final cantidad = _rutasSeleccionadas.length;
    ServicioGestorArchivos.copiarVideos(_rutasSeleccionadas);
    setState(() {
      _rutasSeleccionadas.clear();
    });
    DialogosGestorArchivos.mostrarAviso(
      context,
      cantidad == 1
          ? 'Video copiado. Ve a Carpetas para pegarlo.'
          : '$cantidad videos copiados. Ve a Carpetas para pegarlos.',
    );
  }

  void _alternarSeleccionarTodos() {
    if (_videosVisibles.isEmpty) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      if (_rutasSeleccionadas.length >= _videosVisibles.length) {
        _rutasSeleccionadas.clear();
      } else {
        _rutasSeleccionadas
          ..clear()
          ..addAll(_videosVisibles.map((v) => v.ruta));
      }
    });
  }

  @override
  bool get wantKeepAlive => true;

  /// Desplaza suavemente la lista o cuadrícula hasta el inicio al tocar la pestaña activa.
  void irAlInicio() {
    final ctrl = _modoCuadricula
        ? _controladorScrollCuadricula
        : _controladorScrollLista;
    if (ctrl.hasClients && ctrl.offset > 0) {
      unawaited(
        ctrl.animateTo(
          0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _focoBusqueda.addListener(_alCambiarFocoBusqueda);
    _conteosCategorias = _calcularConteosCategorias();
    _videosVisibles = _calcularVideosVisibles();
    ServicioPreferencias.criterioOrdenNotifier.addListener(
      _alCambiarCriterioGlobal,
    );
    ServicioPreferencias.versionProgreso.addListener(_alCambiarProgresoGlobal);
    ServicioPreferencias.obtenerCriterioOrdenVideos().then((criterio) {
      if (mounted && criterio != _criterioOrden) {
        _criterioOrden = criterio;
        _actualizarVideosVisibles();
      }
    });
    ServicioPreferencias.obtenerModoVistaCuadricula().then((esCuadricula) {
      if (mounted) {
        setState(() {
          _modoCuadricula = esCuadricula;
        });
      }
    });
  }

  void _alCambiarFocoBusqueda() {
    if (!mounted) return;
    if (_buscadorEnfocado != _focoBusqueda.hasFocus) {
      setState(() {
        _buscadorEnfocado = _focoBusqueda.hasFocus;
      });
    }
  }

  void _alCambiarCriterioGlobal() {
    final nuevo = ServicioPreferencias.criterioOrdenNotifier.value;
    if (!mounted || nuevo == _criterioOrden) return;
    _criterioOrden = nuevo;
    _actualizarVideosVisibles();
  }

  void _alCambiarProgresoGlobal() {
    if (!mounted) return;
    _actualizarVideosVisibles();
  }

  @override
  void didUpdateWidget(covariant PestanaTodosLosVideos oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.videos, widget.videos) ||
        oldWidget.videos.length != widget.videos.length) {
      _conteosCategorias = _calcularConteosCategorias();
      _videosVisibles = _calcularVideosVisibles();
    }
  }

  @override
  void dispose() {
    ServicioPreferencias.criterioOrdenNotifier.removeListener(
      _alCambiarCriterioGlobal,
    );
    ServicioPreferencias.versionProgreso.removeListener(
      _alCambiarProgresoGlobal,
    );
    _temporizadorBusqueda?.cancel();
    _focoBusqueda.removeListener(_alCambiarFocoBusqueda);
    _focoBusqueda.dispose();
    _controladorBusqueda.dispose();
    _controladorScrollLista.dispose();
    _controladorScrollCuadricula.dispose();
    super.dispose();
  }

  Map<FiltroCategoria, int> _calcularConteosCategorias() {
    int favoritos = 0;
    int enProgreso = 0;
    int completados = 0;
    int noVistos = 0;

    for (final v in widget.videos) {
      if (v.esFavorito) favoritos++;
      if (v.tieneProgreso) enProgreso++;
      if (v.estaCompletado) {
        completados++;
      } else if (v.posicionGuardadaMs == 0) {
        noVistos++;
      }
    }

    return {
      FiltroCategoria.todos: widget.videos.length,
      FiltroCategoria.favoritos: favoritos,
      FiltroCategoria.enProgreso: enProgreso,
      FiltroCategoria.completados: completados,
      FiltroCategoria.noVistos: noVistos,
    };
  }

  List<ModeloVideo> _calcularVideosVisibles() {
    final filtroNormalizado = _filtroTexto.trim().toLowerCase();
    final lista = widget.videos.where((v) {
      if (_filtroCategoria == FiltroCategoria.favoritos && !v.esFavorito) {
        return false;
      }
      if (_filtroCategoria == FiltroCategoria.enProgreso && !v.tieneProgreso) {
        return false;
      }
      if (_filtroCategoria == FiltroCategoria.completados &&
          !v.estaCompletado) {
        return false;
      }
      if (_filtroCategoria == FiltroCategoria.noVistos &&
          (v.posicionGuardadaMs > 0 || v.estaCompletado)) {
        return false;
      }

      if (filtroNormalizado.isEmpty) return true;
      return v.nombreSinExtension.toLowerCase().contains(filtroNormalizado) ||
          v.carpetaContenedora.toLowerCase().contains(filtroNormalizado);
    }).toList();

    OrdenadorVideos.ordenarVideos(lista, _criterioOrden);
    return lista;
  }

  void _actualizarVideosVisibles() {
    setState(() {
      _conteosCategorias = _calcularConteosCategorias();
      _videosVisibles = _calcularVideosVisibles();
    });
  }

  void _programarBusqueda(String valor) {
    _temporizadorBusqueda?.cancel();
    _temporizadorBusqueda = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      _filtroTexto = valor;
      _actualizarVideosVisibles();
    });
  }

  void _limpiarFiltros() {
    unawaited(HapticFeedback.selectionClick());
    _temporizadorBusqueda?.cancel();
    _controladorBusqueda.clear();
    _filtroTexto = '';
    _filtroCategoria = FiltroCategoria.todos;
    _actualizarVideosVisibles();
  }

  void _alternarModoVista() {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _modoCuadricula = !_modoCuadricula;
    });
    ServicioPreferencias.guardarModoVistaCuadricula(_modoCuadricula);
  }

  Future<void> _mostrarModalOrden() async {
    final seleccionado = await ModalOrdenVideos.mostrar(
      context,
      criterioActual: _criterioOrden,
    );
    if (seleccionado != null && seleccionado != _criterioOrden) {
      _criterioOrden = seleccionado;
      if (mounted) {
        _actualizarVideosVisibles();
      }
      await ServicioPreferencias.guardarCriterioOrdenVideos(seleccionado);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    Theme.of(context);
    final videosFiltrados = _videosVisibles;
    final duracionUi = duracionAnimacionSegura(
      context,
      const Duration(milliseconds: 170),
    );
    final tieneFiltroActivo =
        _filtroTexto.isNotEmpty || _filtroCategoria != FiltroCategoria.todos;

    return Column(
      children: [
        if (_enModoSeleccion)
          BarraSeleccionVideos(
            cantidadSeleccionada: _rutasSeleccionadas.length,
            totalDisponibles: videosFiltrados.length,
            alCortar: _cortarSeleccionados,
            alCopiar: _copiarSeleccionados,
            alAlternarSeleccionarTodos: _alternarSeleccionarTodos,
            alCancelar: () {
              setState(() {
                _rutasSeleccionadas.clear();
              });
            },
          )
        else
          BarraPortapapelesArchivos(alIrACarpetas: widget.alIrACarpetas),

        // 1. BARRA DE BÚSQUEDA CON ENFOQUE ANIMADO Y ACCIONES
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: Row(
            children: [
              Expanded(
                child: AnimatedContainer(
                  duration: duracionUi,
                  curve: Curves.easeOutCubic,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _buscadorEnfocado
                        ? ColoresApp.fondoTarjetaElevada
                        : ColoresApp.fondoTarjeta,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: _buscadorEnfocado
                          ? ColoresApp.bordeAcento
                          : ColoresApp.bordeSutil,
                      width: 1,
                    ),
                  ),
                  child: TextField(
                    controller: _controladorBusqueda,
                    focusNode: _focoBusqueda,
                    style: const TextStyle(
                      color: ColoresApp.textoPrincipal,
                      fontSize: 13.5,
                    ),
                    onChanged: _programarBusqueda,
                    decoration: InputDecoration(
                      hintText: 'Buscar películas, series o carpetas...',
                      hintStyle: const TextStyle(
                        color: ColoresApp.textoSecundario,
                        fontSize: 13,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: _buscadorEnfocado
                            ? ColoresApp.acentoSecundario
                            : ColoresApp.textoSecundario,
                        size: 20,
                      ),
                      suffixIcon: _filtroTexto.isNotEmpty
                          ? IconButton(
                              icon: const Icon(
                                Icons.close_rounded,
                                color: ColoresApp.textoSecundario,
                                size: 18,
                              ),
                              onPressed: () {
                                _temporizadorBusqueda?.cancel();
                                _controladorBusqueda.clear();
                                _filtroTexto = '';
                                _actualizarVideosVisibles();
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Botón alternar Cuadrícula / Lista con icono animado
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: ColoresApp.fondoTarjeta,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(
                      color: ColoresApp.bordeSutil,
                      width: 1,
                    ),
                  ),
                  padding: const EdgeInsets.all(10),
                ),
                icon: AnimatedSwitcher(
                  duration: duracionUi,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.78, end: 1.0).animate(anim),
                      child: child,
                    ),
                  ),
                  child: Icon(
                    _modoCuadricula
                        ? Icons.view_list_rounded
                        : Icons.grid_view_rounded,
                    key: ValueKey(_modoCuadricula),
                    color: ColoresApp.textoPrincipal,
                    size: 20,
                  ),
                ),
                tooltip: _modoCuadricula
                    ? 'Vista en lista'
                    : 'Vista en cuadrícula',
                onPressed: _alternarModoVista,
              ),
              const SizedBox(width: 6),

              // Botón de ordenamiento
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: ColoresApp.fondoTarjeta,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(
                      color: ColoresApp.bordeSutil,
                      width: 1,
                    ),
                  ),
                  padding: const EdgeInsets.all(10),
                ),
                icon: const Icon(
                  Icons.sort_rounded,
                  color: ColoresApp.textoPrincipal,
                  size: 20,
                ),
                tooltip: 'Ordenar',
                onPressed: _mostrarModalOrden,
              ),
            ],
          ),
        ),

        // 2. BARRA DE CHIPS CON ICONOS VECTORIALES Y CONTEO DISCRETO (CERO EMOJIS)
        SizedBox(
          height: 36,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: FiltroCategoria.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 7),
            itemBuilder: (context, i) {
              final cat = FiltroCategoria.values[i];
              final esSeleccionado = cat == _filtroCategoria;
              final conteo = _conteosCategorias[cat] ?? 0;

              return InkWell(
                borderRadius: BorderRadius.circular(11),
                onTap: () {
                  if (esSeleccionado) return;
                  unawaited(HapticFeedback.selectionClick());
                  setState(() {
                    _filtroCategoria = cat;
                  });
                  _actualizarVideosVisibles();
                },
                child: AnimatedContainer(
                  duration: duracionUi,
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: esSeleccionado
                        ? ColoresApp.acentoPrimario.withValues(alpha: 0.20)
                        : ColoresApp.fondoTarjeta,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: esSeleccionado
                          ? ColoresApp.acentoSecundario.withValues(alpha: 0.70)
                          : ColoresApp.bordeSutil,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        cat.icono,
                        size: 14.5,
                        color: esSeleccionado
                            ? ColoresApp.acentoSecundario
                            : ColoresApp.textoSecundario,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        cat.etiqueta,
                        style: TextStyle(
                          color: esSeleccionado
                              ? Colors.white
                              : ColoresApp.textoSecundario,
                          fontWeight: esSeleccionado
                              ? FontWeight.w700
                              : FontWeight.w500,
                          fontSize: 12,
                        ),
                      ),
                      if (cat != FiltroCategoria.todos && conteo > 0) ...[
                        const SizedBox(width: 5),
                        Text(
                          '$conteo',
                          style: TextStyle(
                            color: esSeleccionado
                                ? ColoresApp.acentoSecundario
                                : ColoresApp.textoAtenuado,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // 3. CONTADOR Y ESTADO DE FILTRADO
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Text(
                '${videosFiltrados.length} ${videosFiltrados.length == 1 ? 'video' : 'videos'}',
                style: const TextStyle(
                  color: ColoresApp.textoSecundario,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              if (tieneFiltroActivo) ...[
                const SizedBox(width: 6),
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ColoresApp.acentoSecundario,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'filtrados',
                  style: TextStyle(
                    color: ColoresApp.acentoSecundario,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: _mostrarModalOrden,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _criterioOrden.icono,
                        size: 13,
                        color: ColoresApp.textoSecundario,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _criterioOrden.etiqueta,
                        style: const TextStyle(
                          color: ColoresApp.textoSecundario,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // 4. LISTA O CUADRÍCULA DE VIDEOS CON TRANSICIÓN FLUIDA
        Expanded(
          child: videosFiltrados.isEmpty
              ? Center(
                  child: EntradaSuave(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 66,
                            height: 66,
                            decoration: BoxDecoration(
                              color: ColoresApp.fondoTarjeta,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: ColoresApp.bordeElevado,
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              tieneFiltroActivo
                                  ? Icons.filter_alt_off_rounded
                                  : Icons.video_library_outlined,
                              color: ColoresApp.acentoSecundario,
                              size: 30,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _filtroTexto.isNotEmpty
                                ? 'No se encontraron videos con "$_filtroTexto"'
                                : 'No hay videos en esta sección',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: ColoresApp.textoPrincipal,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (tieneFiltroActivo) ...[
                            const SizedBox(height: 14),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: ColoresApp.acentoSecundario,
                                side: BorderSide(
                                  color: ColoresApp.bordeAcento,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: _limpiarFiltros,
                              icon: const Icon(Icons.restart_alt_rounded, size: 17),
                              label: const Text('Limpiar filtros'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: ColoresApp.acentoSecundario,
                  backgroundColor: ColoresApp.fondoSecundario,
                  onRefresh: widget.alRefrescar,
                  child: _modoCuadricula
                      ? LayoutBuilder(
                          builder: (context, constraints) {
                            final columnas = constraints.maxWidth >= 840
                                ? 4
                                : (constraints.maxWidth >= 540 ? 3 : 2);
                            final anchoDisponible =
                                (constraints.maxWidth - 28 - 20).clamp(
                                  120.0,
                                  4000.0,
                                );
                            final anchoCelda =
                                (anchoDisponible - (columnas - 1) * 10) /
                                columnas;
                            final altoFila = (anchoCelda / 0.86) + 10.0;

                            return EnvoltorioBarraIndiceAlfabetico(
                              nombres: videosFiltrados
                                  .map((v) => v.nombreSinExtension)
                                  .toList(growable: false),
                              scrollController: _controladorScrollCuadricula,
                              ordenInverso:
                                  _criterioOrden ==
                                  CriterioOrdenVideos.nombreDesc,
                              calcularOffsetParaIndice: (idx) =>
                                  6.0 + (idx ~/ columnas) * altoFila,
                              child: Scrollbar(
                                controller: _controladorScrollCuadricula,
                                interactive: true,
                                radius: const Radius.circular(6),
                                thickness: 4,
                                child: GridView.builder(
                                  controller: _controladorScrollCuadricula,
                                  key: const PageStorageKey('grid_videos'),
                                  padding: EdgeInsets.fromLTRB(
                                    14,
                                    6,
                                    14,
                                    84 + MediaQuery.paddingOf(context).bottom,
                                  ),
                                  cacheExtent: 380,
                                  physics: const BouncingScrollPhysics(
                                    parent: AlwaysScrollableScrollPhysics(),
                                  ),
                                  gridDelegate:
                                      SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: columnas,
                                        childAspectRatio: 0.86,
                                        crossAxisSpacing: 10,
                                        mainAxisSpacing: 10,
                                      ),
                                  itemCount: videosFiltrados.length,
                                  itemBuilder: (context, index) {
                                    final video = videosFiltrados[index];
                                    final seleccionado = _rutasSeleccionadas
                                        .contains(video.ruta);
                                    return RepaintBoundary(
                                      key: ValueKey(video.ruta),
                                      child: TarjetaVideoCuadricula(
                                        video: video,
                                        modoSeleccion: _enModoSeleccion,
                                        estaSeleccionado: seleccionado,
                                        alMantenerPresionado: () =>
                                            _alternarSeleccionVideo(video.ruta),
                                        alPresionar: () async {
                                          if (_enModoSeleccion) {
                                            _alternarSeleccionVideo(video.ruta);
                                            return;
                                          }
                                          await PantallaReproductor.abrir(
                                            context,
                                            video,
                                            listaReproduccion: videosFiltrados,
                                            indiceInicial: index,
                                          );
                                          widget.alActualizar();
                                          _actualizarVideosVisibles();
                                        },
                                        alAlternarFavorito: () {
                                          widget.alActualizar();
                                          _actualizarVideosVisibles();
                                        },
                                        alReiniciarProgreso: () {
                                          widget.alActualizar();
                                          _actualizarVideosVisibles();
                                        },
                                        alActualizar: () {
                                          widget.alActualizar();
                                          _actualizarVideosVisibles();
                                        },
                                      ),
                                    );
                                  },
                                ),
                              ),
                            );
                          },
                        )
                      : EnvoltorioBarraIndiceAlfabetico(
                          nombres: videosFiltrados
                              .map((v) => v.nombreSinExtension)
                              .toList(growable: false),
                          scrollController: _controladorScrollLista,
                          ordenInverso:
                              _criterioOrden == CriterioOrdenVideos.nombreDesc,
                          calcularOffsetParaIndice: (idx) => 4.0 + (idx * 86.0),
                          child: Scrollbar(
                            controller: _controladorScrollLista,
                            interactive: true,
                            radius: const Radius.circular(6),
                            thickness: 4,
                            child: ListView.builder(
                              controller: _controladorScrollLista,
                              key: const PageStorageKey('lista_videos'),
                              itemExtent: 86,
                              padding: EdgeInsets.only(
                                top: 4,
                                bottom:
                                    84 + MediaQuery.paddingOf(context).bottom,
                              ),
                              cacheExtent: 380,
                              physics: const BouncingScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics(),
                              ),
                              itemCount: videosFiltrados.length,
                              itemBuilder: (context, index) {
                                final video = videosFiltrados[index];
                                final seleccionado = _rutasSeleccionadas
                                    .contains(video.ruta);
                                return RepaintBoundary(
                                  key: ValueKey(video.ruta),
                                  child: TarjetaVideo(
                                    video: video,
                                    modoSeleccion: _enModoSeleccion,
                                    estaSeleccionado: seleccionado,
                                    alMantenerPresionado: () =>
                                        _alternarSeleccionVideo(video.ruta),
                                    alPresionar: () async {
                                      if (_enModoSeleccion) {
                                        _alternarSeleccionVideo(video.ruta);
                                        return;
                                      }
                                      await PantallaReproductor.abrir(
                                        context,
                                        video,
                                        listaReproduccion: videosFiltrados,
                                        indiceInicial: index,
                                      );
                                      widget.alActualizar();
                                      _actualizarVideosVisibles();
                                    },
                                    alAlternarFavorito: () {
                                      widget.alActualizar();
                                      _actualizarVideosVisibles();
                                    },
                                    alReiniciarProgreso: () {
                                      widget.alActualizar();
                                      _actualizarVideosVisibles();
                                    },
                                    alActualizar: () {
                                      widget.alActualizar();
                                      _actualizarVideosVisibles();
                                    },
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                ),
        ),
      ],
    );
  }
}
