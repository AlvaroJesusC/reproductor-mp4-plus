import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../constantes/colores_app.dart';
import '../../modelos/modelo_carpeta_video.dart';
import '../../modelos/modelo_orden_videos.dart';
import '../../servicios/servicio_almacenamiento_video.dart';
import '../../servicios/servicio_gestor_archivos.dart';
import '../../servicios/servicio_preferencias.dart';
import '../../widgets/barra_indice_alfabetico.dart';
import '../../widgets/dialogos_gestor_archivos.dart';
import '../../widgets/micro_interacciones.dart';
import '../../widgets/modal_orden_videos.dart';
import '../../widgets/tarjeta_carpeta.dart';
import '../../widgets/tarjeta_video.dart';
import '../pantalla_reproductor.dart';

/// Pestaña de carpetas estilo colección multimedia con migas de pan y alto rendimiento.
class PestanaCarpetas extends StatefulWidget {
  final List<ModeloCarpetaVideo> carpetasGlobales;
  final Future<void> Function() alRefrescar;
  final VoidCallback alActualizar;

  const PestanaCarpetas({
    super.key,
    required this.carpetasGlobales,
    required this.alRefrescar,
    required this.alActualizar,
  });

  @override
  State<PestanaCarpetas> createState() => PestanaCarpetasState();
}

class PestanaCarpetasState extends State<PestanaCarpetas>
    with AutomaticKeepAliveClientMixin {
  String? _rutaRaizPersonalizada;
  String? _rutaActualExploracion;
  final List<String> _pilaNavegacionRutas = [];

  // Caché instantánea en memoria por ruta y memoria de scroll por nivel
  final Map<String, ResultadoExploracionDirectorio> _cacheDirectorios = {};
  final Map<String, double> _offsetsScrollPorRuta = {};
  int _idNavegacion = 0;
  int _direccionTransicion = 1; // 1 = profundizar, -1 = retroceder

  ResultadoExploracionDirectorio? _resultadoActual;
  List<String> _nombresIndiceActual = const [];
  List<String> _nombresIndiceGlobales = const [];
  bool _estaCargandoDirectorio = false;
  bool _modoTodasLasCarpetas = false;
  bool _mostrarCarpetasOcultas = false;
  final Set<String> _rutasSeleccionadas = {};
  CriterioOrdenVideos _criterioOrden =
      ServicioPreferencias.criterioOrdenNotifier.value;

  bool get _enModoSeleccion => _rutasSeleccionadas.isNotEmpty;

  final ScrollController _scrollControllerMigas = ScrollController();
  final Map<String, ScrollController> _scrollControllersPorRuta = {};
  final ScrollController _scrollControllerTodas = ScrollController();

  ScrollController _obtenerScrollControllerRuta(String ruta) {
    return _scrollControllersPorRuta.putIfAbsent(
      ruta,
      () => ScrollController(
        initialScrollOffset: _offsetsScrollPorRuta[ruta] ?? 0.0,
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;

  /// Desplaza suavemente la lista de carpetas al inicio al tocar la pestaña activa.
  void irAlInicio() {
    final ScrollController? ctrl = _modoTodasLasCarpetas
        ? _scrollControllerTodas
        : (_rutaActualExploracion != null
              ? _scrollControllersPorRuta[_rutaActualExploracion!]
              : null);
    if (ctrl != null && ctrl.hasClients && ctrl.offset > 0) {
      unawaited(
        ctrl.animateTo(
          0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  List<String> _construirNombresIndiceResultado(
    ResultadoExploracionDirectorio? resultado,
  ) {
    if (resultado == null) return const [];
    return List<String>.unmodifiable([
      for (final c in resultado.subcarpetas) c.nombre,
      for (final v in resultado.videosDirectos) v.nombreSinExtension,
    ]);
  }

  List<String> _construirNombresIndiceGlobales(
    List<ModeloCarpetaVideo> carpetas,
  ) {
    return List<String>.generate(
      carpetas.length,
      (i) => carpetas[i].nombre,
      growable: false,
    );
  }

  @override
  void initState() {
    super.initState();
    _nombresIndiceGlobales = _construirNombresIndiceGlobales(
      widget.carpetasGlobales,
    );
    ServicioPreferencias.criterioOrdenNotifier.addListener(
      _alCambiarCriterioGlobal,
    );
    ServicioGestorArchivos.versionArchivos.addListener(
      _alCambiarArchivosGlobal,
    );
    _cargarRutaConfigurada();
  }

  @override
  void didUpdateWidget(covariant PestanaCarpetas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.carpetasGlobales, widget.carpetasGlobales) ||
        oldWidget.carpetasGlobales.length != widget.carpetasGlobales.length) {
      _nombresIndiceGlobales = _construirNombresIndiceGlobales(
        widget.carpetasGlobales,
      );
    }
  }

  @override
  void dispose() {
    ServicioPreferencias.criterioOrdenNotifier.removeListener(
      _alCambiarCriterioGlobal,
    );
    ServicioGestorArchivos.versionArchivos.removeListener(
      _alCambiarArchivosGlobal,
    );
    _scrollControllerMigas.dispose();
    for (final ctrl in _scrollControllersPorRuta.values) {
      ctrl.dispose();
    }
    _scrollControllersPorRuta.clear();
    _scrollControllerTodas.dispose();
    super.dispose();
  }

  void _alCambiarArchivosGlobal() {
    if (!mounted) return;
    _cacheDirectorios.clear();
    if (_rutasSeleccionadas.isNotEmpty) {
      setState(() {
        _rutasSeleccionadas.clear();
      });
    }
    if (!_modoTodasLasCarpetas && _rutaActualExploracion != null) {
      unawaited(
        _navegarADirectorio(_rutaActualExploracion!, forzarRecarga: true),
      );
    }
  }

  void _alCambiarCriterioGlobal() {
    final nuevo = ServicioPreferencias.criterioOrdenNotifier.value;
    if (!mounted || nuevo == _criterioOrden) return;
    _criterioOrden = nuevo;
    _reordenarResultadoActualEnMemoria();
  }

  void _reordenarResultadoActualEnMemoria() {
    final actual = _resultadoActual;
    if (actual == null) {
      if (mounted) setState(() {});
      return;
    }

    final subcarpetasOrdenadas = List<ModeloCarpetaVideo>.from(
      actual.subcarpetas,
    );
    OrdenadorVideos.ordenarCarpetas(
      subcarpetasOrdenadas,
      descendente: _criterioOrden == CriterioOrdenVideos.nombreDesc,
    );
    final videosOrdenados = OrdenadorVideos.videosOrdenados(
      actual.videosDirectos,
      _criterioOrden,
    );

    final nuevoResultado = ResultadoExploracionDirectorio(
      rutaActual: actual.rutaActual,
      nombreActual: actual.nombreActual,
      rutaPadre: actual.rutaPadre,
      subcarpetas: subcarpetasOrdenadas,
      videosDirectos: videosOrdenados,
    );
    setState(() {
      _resultadoActual = nuevoResultado;
      _nombresIndiceActual = _construirNombresIndiceResultado(nuevoResultado);
    });
  }

  Future<void> _mostrarModalOrden() async {
    final seleccionado = await ModalOrdenVideos.mostrar(
      context,
      criterioActual: _criterioOrden,
    );
    if (seleccionado != null && seleccionado != _criterioOrden) {
      _criterioOrden = seleccionado;
      if (mounted) {
        _reordenarResultadoActualEnMemoria();
      }
      await ServicioPreferencias.guardarCriterioOrdenVideos(seleccionado);
    }
  }

  /// Carga la ruta configurada en caché o '/storage/emulated/0/Movies'.
  Future<void> _cargarRutaConfigurada() async {
    final rutaGuardada =
        await ServicioPreferencias.obtenerCarpetaRaizPersonalizada();
    if (rutaGuardada != null && await Directory(rutaGuardada).exists()) {
      _rutaRaizPersonalizada = rutaGuardada;
      _navegarADirectorio(rutaGuardada, limpiarPila: true);
    } else {
      const rutaMovies = '/storage/emulated/0/Movies';
      if (await Directory(rutaMovies).exists()) {
        _rutaRaizPersonalizada = rutaMovies;
        await ServicioPreferencias.guardarCarpetaRaizPersonalizada(rutaMovies);
        _navegarADirectorio(rutaMovies, limpiarPila: true);
      } else {
        setState(() {
          _modoTodasLasCarpetas = true;
        });
      }
    }
  }

  String _claveCacheRuta(String ruta) => '$ruta|$_mostrarCarpetasOcultas';

  ResultadoExploracionDirectorio _ordenarResultado(
    ResultadoExploracionDirectorio base,
    CriterioOrdenVideos criterio,
  ) {
    final subcarpetasOrdenadas = List<ModeloCarpetaVideo>.from(
      base.subcarpetas,
    );
    OrdenadorVideos.ordenarCarpetas(
      subcarpetasOrdenadas,
      descendente: criterio == CriterioOrdenVideos.nombreDesc,
    );
    final videosOrdenados = OrdenadorVideos.videosOrdenados(
      base.videosDirectos,
      criterio,
    );
    return ResultadoExploracionDirectorio(
      rutaActual: base.rutaActual,
      nombreActual: base.nombreActual,
      rutaPadre: base.rutaPadre,
      subcarpetas: subcarpetasOrdenadas,
      videosDirectos: videosOrdenados,
    );
  }

  bool _cambioContenidoDirectorio(
    ResultadoExploracionDirectorio a,
    ResultadoExploracionDirectorio b,
  ) {
    if (a.subcarpetas.length != b.subcarpetas.length ||
        a.videosDirectos.length != b.videosDirectos.length) {
      return true;
    }
    for (int i = 0; i < a.subcarpetas.length; i++) {
      if (a.subcarpetas[i].ruta != b.subcarpetas[i].ruta ||
          a.subcarpetas[i].cantidadVideos != b.subcarpetas[i].cantidadVideos) {
        return true;
      }
    }
    for (int i = 0; i < a.videosDirectos.length; i++) {
      if (a.videosDirectos[i].ruta != b.videosDirectos[i].ruta ||
          a.videosDirectos[i].posicionGuardadaMs !=
              b.videosDirectos[i].posicionGuardadaMs ||
          a.videosDirectos[i].estaCompletado !=
              b.videosDirectos[i].estaCompletado) {
        return true;
      }
    }
    return false;
  }

  void _guardarScrollActual() {
    final rutaActual = _rutaActualExploracion;
    if (rutaActual == null) return;
    final ctrl = _scrollControllersPorRuta[rutaActual];
    if (ctrl != null && ctrl.hasClients && ctrl.positions.length == 1) {
      _offsetsScrollPorRuta[rutaActual] = ctrl.offset;
    }
  }

  void _restaurarScrollParaRuta(String ruta, {required bool restaurarOffset}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scrollControllerMigas.hasClients) {
        unawaited(
          _scrollControllerMigas.animateTo(
            _scrollControllerMigas.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          ),
        );
      }
      final ctrl = _scrollControllersPorRuta[ruta];
      if (ctrl != null && ctrl.hasClients && ctrl.positions.length == 1) {
        final objetivo = restaurarOffset
            ? (_offsetsScrollPorRuta[ruta] ?? 0.0)
            : 0.0;
        final maximo = ctrl.position.maxScrollExtent;
        ctrl.jumpTo(objetivo.clamp(0.0, maximo));
      }
    });
  }

  /// Navega a un directorio específico mostrando resultados instantáneos desde caché
  /// (cero spinner al retroceder o revisitar) y revalidando en segundo plano.
  Future<void> _navegarADirectorio(
    String ruta, {
    bool limpiarPila = false,
    bool esRetroceso = false,
    bool forzarRecarga = false,
  }) async {
    _guardarScrollActual();
    final idActual = ++_idNavegacion;
    final criterio = ServicioPreferencias.criterioOrdenNotifier.value;
    _criterioOrden = criterio;

    final clave = _claveCacheRuta(ruta);
    final cacheado = forzarRecarga ? null : _cacheDirectorios[clave];
    final resultadoInmediato = cacheado != null
        ? _ordenarResultado(cacheado, criterio)
        : null;

    setState(() {
      _rutasSeleccionadas.clear();
      _direccionTransicion = esRetroceso ? -1 : 1;
      _modoTodasLasCarpetas = false;
      if (limpiarPila) {
        _pilaNavegacionRutas.clear();
      }
      if (!_pilaNavegacionRutas.contains(ruta)) {
        _pilaNavegacionRutas.add(ruta);
      } else {
        final idx = _pilaNavegacionRutas.indexOf(ruta);
        if (idx >= 0 && idx < _pilaNavegacionRutas.length - 1) {
          _pilaNavegacionRutas.removeRange(idx + 1, _pilaNavegacionRutas.length);
        }
      }
      _rutaActualExploracion = ruta;
      if (resultadoInmediato != null) {
        _resultadoActual = resultadoInmediato;
        _nombresIndiceActual = _construirNombresIndiceResultado(
          resultadoInmediato,
        );
        _estaCargandoDirectorio = false;
      } else if (!forzarRecarga) {
        _estaCargandoDirectorio = true;
      }
    });

    if (resultadoInmediato != null) {
      _restaurarScrollParaRuta(ruta, restaurarOffset: esRetroceso);
    }

    final resultado =
        await ServicioAlmacenamientoVideo.explorarDirectorioJerarquico(
          ruta,
          mostrarOcultos: _mostrarCarpetasOcultas,
          criterioOrden: criterio,
        );

    if (!mounted || idActual != _idNavegacion) return;
    _cacheDirectorios[clave] = resultado;

    final yaMostrado = resultadoInmediato != null;
    if (!yaMostrado || _cambioContenidoDirectorio(resultadoInmediato, resultado)) {
      setState(() {
        _resultadoActual = resultado;
        _nombresIndiceActual = _construirNombresIndiceResultado(resultado);
        _estaCargandoDirectorio = false;
      });
      if (!yaMostrado) {
        _restaurarScrollParaRuta(ruta, restaurarOffset: esRetroceso);
      }
    }
  }

  /// Retrocede un nivel en la jerarquía de carpetas restaurando scroll instantáneamente.
  void _retrocederNivel() {
    if (_pilaNavegacionRutas.length > 1) {
      _pilaNavegacionRutas.removeLast();
      final rutaAnterior = _pilaNavegacionRutas.last;
      unawaited(_navegarADirectorio(rutaAnterior, esRetroceso: true));
    }
  }

  /// Método público para retroceder cuando se presiona el botón Atrás del sistema.
  /// Devuelve true si retrocedió dentro de las carpetas, o false si ya está en la raíz.
  bool retrocederSiEsPosible() {
    if (_enModoSeleccion) {
      setState(() {
        _rutasSeleccionadas.clear();
      });
      return true;
    }

    if (_modoTodasLasCarpetas) {
      if (_rutaRaizPersonalizada != null) {
        _navegarADirectorio(_rutaRaizPersonalizada!, limpiarPila: true);
        return true;
      }
      return false;
    }

    if (_pilaNavegacionRutas.length > 1) {
      _retrocederNivel();
      return true;
    }
    return false;
  }

  bool _puedeRenombrarDirectorioActual() {
    final ruta = _rutaActualExploracion;
    if (_modoTodasLasCarpetas || ruta == null || ruta.isEmpty) return false;
    final norm = ruta.endsWith(Platform.pathSeparator) && ruta.length > 1
        ? ruta.substring(0, ruta.length - 1)
        : ruta;
    return norm != '/storage/emulated/0' && norm != '/';
  }

  String _reemplazarPrefijoRuta(
    String ruta,
    String carpetaAnterior,
    String carpetaNueva,
  ) {
    final sep = Platform.pathSeparator;
    final prefijo = carpetaAnterior.endsWith(sep)
        ? carpetaAnterior
        : '$carpetaAnterior$sep';
    final prefijoNuevo = carpetaNueva.endsWith(sep)
        ? carpetaNueva
        : '$carpetaNueva$sep';
    if (ruta == carpetaAnterior) return carpetaNueva;
    if (ruta.startsWith(prefijo)) {
      return '$prefijoNuevo${ruta.substring(prefijo.length)}';
    }
    return ruta;
  }

  Future<void> _renombrarCarpeta(ModeloCarpetaVideo carpeta) async {
    final resultado = await DialogosGestorArchivos.mostrarRenombrarCarpeta(
      context,
      rutaCarpeta: carpeta.ruta,
      nombreActual: carpeta.nombre,
    );
    if (resultado == null || !resultado.exito || resultado.rutaResultante == null) {
      return;
    }
    final nuevaRuta = resultado.rutaResultante!;
    if (nuevaRuta == carpeta.ruta) return;

    _cacheDirectorios.clear();
    if (_rutaRaizPersonalizada != null) {
      _rutaRaizPersonalizada = _reemplazarPrefijoRuta(
        _rutaRaizPersonalizada!,
        carpeta.ruta,
        nuevaRuta,
      );
    }
    for (var i = 0; i < _pilaNavegacionRutas.length; i++) {
      _pilaNavegacionRutas[i] = _reemplazarPrefijoRuta(
        _pilaNavegacionRutas[i],
        carpeta.ruta,
        nuevaRuta,
      );
    }
    if (_rutaActualExploracion != null) {
      _rutaActualExploracion = _reemplazarPrefijoRuta(
        _rutaActualExploracion!,
        carpeta.ruta,
        nuevaRuta,
      );
    }
    if (!_modoTodasLasCarpetas && _rutaActualExploracion != null && mounted) {
      await _navegarADirectorio(_rutaActualExploracion!, forzarRecarga: true);
    }
  }

  Future<void> _renombrarCarpetaActual() async {
    if (!_puedeRenombrarDirectorioActual()) return;
    final ruta = _rutaActualExploracion!;
    final nombre =
        _resultadoActual?.nombreActual ?? ruta.split(Platform.pathSeparator).last;
    await _renombrarCarpeta(
      ModeloCarpetaVideo(ruta: ruta, nombre: nombre, videos: const []),
    );
  }

  Future<void> _crearSubcarpetaAqui() async {
    final ruta = _rutaActualExploracion;
    if (_modoTodasLasCarpetas || ruta == null || ruta.isEmpty) return;
    final resultado = await DialogosGestorArchivos.mostrarCrearCarpeta(
      context,
      directorioPadre: ruta,
    );
    if (resultado != null && resultado.exito && mounted) {
      _cacheDirectorios.clear();
      await _navegarADirectorio(ruta, forzarRecarga: true);
    }
  }

  Future<void> _pegarEnDirectorio(String rutaDestino) async {
    final resultado = await DialogosGestorArchivos.pegarEnCarpeta(
      context,
      rutaDestino: rutaDestino,
    );
    if (resultado != null && resultado.exito && mounted) {
      _cacheDirectorios.clear();
      if (!_modoTodasLasCarpetas && _rutaActualExploracion != null) {
        await _navegarADirectorio(_rutaActualExploracion!, forzarRecarga: true);
      }
    }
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
          ? 'Video cortado. Abre la carpeta destino y pulsa "Pegar aquí".'
          : '$cantidad videos cortados. Abre la carpeta destino y pulsa "Pegar aquí".',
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
          ? 'Video copiado. Abre la carpeta destino y pulsa "Pegar aquí".'
          : '$cantidad videos copiados. Abre la carpeta destino y pulsa "Pegar aquí".',
    );
  }

  void _alternarSeleccionarTodosVideos() {
    final videos = _resultadoActual?.videosDirectos ?? const [];
    if (videos.isEmpty) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      if (_rutasSeleccionadas.length >= videos.length) {
        _rutasSeleccionadas.clear();
      } else {
        _rutasSeleccionadas
          ..clear()
          ..addAll(videos.map((v) => v.ruta));
      }
    });
  }

  /// Abre el selector de directorios para que el usuario elija su carpeta personalizada.
  Future<void> _elegirNuevaCarpetaRaiz() async {
    final nuevaRuta =
        await ServicioAlmacenamientoVideo.seleccionarCarpetaPersonalizada();
    if (nuevaRuta != null && mounted) {
      setState(() {
        _rutaRaizPersonalizada = nuevaRuta;
      });
      await _navegarADirectorio(nuevaRuta, limpiarPila: true);
      widget.alActualizar();
    }
  }

  /// Descompone la ruta actual en segmentos amigables para las migas de pan (Breadcrumbs).
  List<({String etiqueta, String ruta})> _obtenerSegmentosMigas() {
    final List<({String etiqueta, String ruta})> segmentos = [
      (etiqueta: 'Explorar', ruta: '/storage/emulated/0'),
    ];

    if (_rutaActualExploracion == null || _rutaActualExploracion!.isEmpty) {
      return segmentos;
    }

    final ruta = _rutaActualExploracion!;
    final partes = ruta
        .split(Platform.pathSeparator)
        .where((p) => p.isNotEmpty)
        .toList();

    String acumulado = '';
    for (int i = 0; i < partes.length; i++) {
      final parte = partes[i];
      acumulado += Platform.pathSeparator + parte;

      if (parte == 'storage' || parte == 'emulated') {
        continue;
      }

      String etiquetaVisual = parte;
      if (parte == '0') {
        etiquetaVisual = 'Memoria interna';
      }

      segmentos.add((etiqueta: etiquetaVisual, ruta: acumulado));
    }

    return segmentos;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    Theme.of(context);
    return Column(
      children: [
        // 1. BARRA DE MIGAS DE PAN (BREADCRUMBS) ESTILO EXPLORADOR CINEMÁTICO
        _construirBarraMigasDePan(),

        // 1.5 BARRA DE SELECCIÓN MÚLTIPLE O PORTAPAPELES (CORTAR / COPIAR / PEGAR)
        if (_enModoSeleccion)
          BarraSeleccionVideos(
            cantidadSeleccionada: _rutasSeleccionadas.length,
            totalDisponibles: _resultadoActual?.videosDirectos.length ?? 0,
            alCortar: _cortarSeleccionados,
            alCopiar: _copiarSeleccionados,
            alAlternarSeleccionarTodos: _alternarSeleccionarTodosVideos,
            alCancelar: () {
              setState(() {
                _rutasSeleccionadas.clear();
              });
            },
          )
        else
          BarraPortapapelesArchivos(
            nombreDestino: !_modoTodasLasCarpetas
                ? _resultadoActual?.nombreActual
                : null,
            alPegarAqui:
                (!_modoTodasLasCarpetas && _rutaActualExploracion != null)
                ? () => _pegarEnDirectorio(_rutaActualExploracion!)
                : null,
          ),

        // 2. LISTA DE ELEMENTOS VIRTUALIZADA CON TRANSICIÓN DIRECCIONAL FLUIDA
        Expanded(
          child: _modoTodasLasCarpetas
              ? _construirVistaTodasLasCarpetas()
              : AnimatedSwitcher(
                  duration: duracionAnimacionSegura(
                    context,
                    const Duration(milliseconds: 170),
                  ),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final esEntrante =
                        child.key == ValueKey(_rutaActualExploracion ?? '');
                    final offsetInicial = esEntrante
                        ? Offset(0.06 * _direccionTransicion, 0)
                        : Offset(-0.04 * _direccionTransicion, 0);
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: offsetInicial,
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey(_rutaActualExploracion ?? ''),
                    child: _construirVistaJerarquicaLazy(),
                  ),
                ),
        ),
      ],
    );
  }

  /// Barra de navegación superior con migas de pan estilo "Explorar > Memoria interna > Movies > ..."
  Widget _construirBarraMigasDePan() {
    final segmentos = _obtenerSegmentosMigas();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        color: ColoresApp.fondoSecundario,
        border: Border(
          bottom: BorderSide(color: ColoresApp.bordeSutil, width: 1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              controller: _scrollControllerMigas,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  for (int i = 0; i < segmentos.length; i++) ...[
                    if (i > 0)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 3),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          color: ColoresApp.textoAtenuado,
                          size: 16,
                        ),
                      ),
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () {
                        final seg = segmentos[i];
                        if (seg.ruta == _rutaActualExploracion) return;
                        final esAtras = i < segmentos.length - 1;
                        unawaited(
                          _navegarADirectorio(seg.ruta, esRetroceso: esAtras),
                        );
                      },
                      child: AnimatedContainer(
                        duration: duracionAnimacionSegura(
                          context,
                          const Duration(milliseconds: 160),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4.5,
                        ),
                        decoration: BoxDecoration(
                          color: i == segmentos.length - 1
                              ? ColoresApp.acentoPrimario.withValues(alpha: 0.16)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: i == segmentos.length - 1
                              ? Border.all(
                                  color: ColoresApp.bordeAcento,
                                  width: 0.9,
                                )
                              : null,
                        ),
                        child: Text(
                          segmentos[i].etiqueta,
                          style: TextStyle(
                            color: i == segmentos.length - 1
                                ? ColoresApp.textoPrincipal
                                : ColoresApp.textoSecundario,
                            fontWeight: i == segmentos.length - 1
                                ? FontWeight.w700
                                : FontWeight.w500,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Botón rápido para elegir el criterio de ordenación (predeterminado: natural A-Z)
          IconButton(
            icon: const Icon(
              Icons.sort_rounded,
              color: ColoresApp.textoSecundario,
              size: 20,
            ),
            tooltip: 'Ordenar (${_criterioOrden.etiqueta})',
            visualDensity: VisualDensity.compact,
            onPressed: _mostrarModalOrden,
          ),

          // Botón rápido para crear nueva subcarpeta en el directorio actual
          if (!_modoTodasLasCarpetas && _rutaActualExploracion != null)
            IconButton(
              icon: const Icon(
                Icons.create_new_folder_outlined,
                color: ColoresApp.textoSecundario,
                size: 20,
              ),
              tooltip: 'Nueva carpeta',
              visualDensity: VisualDensity.compact,
              onPressed: _crearSubcarpetaAqui,
            ),

          // Menú de opciones de la barra de migas
          PopupMenuButton<String>(
            icon: const Icon(
              Icons.more_vert_rounded,
              color: ColoresApp.textoSecundario,
              size: 20,
            ),
            color: ColoresApp.fondoTarjeta,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: ColoresApp.bordeSutil, width: 1),
            ),
            onSelected: (opcion) async {
              if (opcion == 'nueva_carpeta') {
                await _crearSubcarpetaAqui();
              } else if (opcion == 'renombrar_actual') {
                await _renombrarCarpetaActual();
              } else if (opcion == 'cambiar_raiz') {
                _elegirNuevaCarpetaRaiz();
              } else if (opcion == 'alternar_ocultos') {
                setState(() {
                  _mostrarCarpetasOcultas = !_mostrarCarpetasOcultas;
                });
                if (_rutaActualExploracion != null) {
                  _navegarADirectorio(_rutaActualExploracion!);
                }
              } else if (opcion == 'ver_todas') {
                setState(() {
                  _modoTodasLasCarpetas = true;
                });
              } else if (opcion == 'ir_raiz') {
                if (_rutaRaizPersonalizada != null) {
                  _navegarADirectorio(
                    _rutaRaizPersonalizada!,
                    limpiarPila: true,
                  );
                }
              }
            },
            itemBuilder: (ctx) => [
              if (!_modoTodasLasCarpetas && _rutaActualExploracion != null)
                PopupMenuItem(
                  value: 'nueva_carpeta',
                  child: Row(
                    children: [
                      Icon(
                        Icons.create_new_folder_rounded,
                        color: ColoresApp.acentoPrimario,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      const Flexible(
                        child: Text(
                          'Nueva carpeta aquí',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              if (_puedeRenombrarDirectorioActual())
                PopupMenuItem(
                  value: 'renombrar_actual',
                  child: Row(
                    children: [
                      Icon(
                        Icons.drive_file_rename_outline_rounded,
                        color: ColoresApp.acentoSecundario,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      const Flexible(
                        child: Text(
                          'Renombrar carpeta actual',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              PopupMenuItem(
                value: 'cambiar_raiz',
                child: Row(
                  children: [
                    Icon(
                      Icons.folder_open_rounded,
                      color: ColoresApp.acentoPrimario,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    const Text('Elegir Carpeta Raíz'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'alternar_ocultos',
                child: Row(
                  children: [
                    Icon(
                      _mostrarCarpetasOcultas
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _mostrarCarpetasOcultas
                          ? 'Ocultar archivos (.)'
                          : 'Mostrar archivos (.)',
                    ),
                  ],
                ),
              ),
              if (_rutaRaizPersonalizada != null)
                const PopupMenuItem(
                  value: 'ir_raiz',
                  child: Row(
                    children: [
                      Icon(Icons.home_rounded, color: Colors.white, size: 18),
                      SizedBox(width: 10),
                      Text('Ir a Carpeta Raíz Guardada'),
                    ],
                  ),
                ),
              const PopupMenuItem(
                value: 'ver_todas',
                child: Row(
                  children: [
                    Icon(
                      Icons.grid_view_rounded,
                      color: ColoresApp.textoSecundario,
                      size: 18,
                    ),
                    SizedBox(width: 10),
                    Text('Ver Todas las Carpetas del Teléfono'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Vista jerárquica con diseño minimalista de colecciones multimedia.
  Widget _construirVistaJerarquicaLazy() {
    if (_estaCargandoDirectorio) {
      return Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(ColoresApp.acentoPrimario),
        ),
      );
    }

    final resultado = _resultadoActual;
    if (resultado == null || resultado.estaVacia) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: ColoresApp.fondoTarjeta,
                  shape: BoxShape.circle,
                  border: Border.all(color: ColoresApp.bordeSutil, width: 1),
                ),
                child: const Icon(
                  Icons.folder_open_rounded,
                  color: ColoresApp.textoAtenuado,
                  size: 32,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Carpeta vacía',
                style: TextStyle(
                  color: ColoresApp.textoPrincipal,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'No se encontraron videos o subcarpetas aquí.',
                style: TextStyle(
                  color: ColoresApp.textoSecundario,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 18),
              if (_pilaNavegacionRutas.length > 1)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ColoresApp.fondoTarjeta,
                    side: const BorderSide(
                      color: ColoresApp.bordeSutil,
                      width: 1,
                    ),
                  ),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  label: const Text(
                    'Subir nivel',
                    style: TextStyle(color: Colors.white),
                  ),
                  onPressed: _retrocederNivel,
                ),
            ],
          ),
        ),
      );
    }

    final subcarpetas = resultado.subcarpetas;
    final videos = resultado.videosDirectos;
    final controladorScroll = _obtenerScrollControllerRuta(
      resultado.rutaActual,
    );

    const double altoEstimadoCarpeta = 71.0;

    return RefreshIndicator(
      color: ColoresApp.acentoPrimario,
      backgroundColor: ColoresApp.fondoSecundario,
      onRefresh: () async {
        _cacheDirectorios.clear();
        ServicioAlmacenamientoVideo.limpiarCache();
        if (_rutaActualExploracion != null) {
          await _navegarADirectorio(
            _rutaActualExploracion!,
            forzarRecarga: true,
          );
        }
      },
      child: EnvoltorioBarraIndiceAlfabetico(
        nombres: _nombresIndiceActual,
        scrollController: controladorScroll,
        ordenInverso: _criterioOrden == CriterioOrdenVideos.nombreDesc,
        calcularOffsetParaIndice: (idx) {
          if (idx < subcarpetas.length) {
            return idx * altoEstimadoCarpeta;
          }
          return (subcarpetas.length * altoEstimadoCarpeta) +
              ((idx - subcarpetas.length) * 86.0);
        },
        child: Scrollbar(
          controller: controladorScroll,
          interactive: true,
          radius: const Radius.circular(6),
          thickness: 4,
          child: CustomScrollView(
            controller: controladorScroll,
            cacheExtent: 550,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
            // 1. LISTA DE SUBCARPETAS (Colecciones multimedia)
            if (subcarpetas.isNotEmpty)
              SliverList.builder(
                itemCount: subcarpetas.length,
                itemBuilder: (context, index) {
                  final subcarpeta = subcarpetas[index];
                  return TarjetaCarpeta(
                    key: ValueKey(subcarpeta.ruta),
                    carpeta: subcarpeta,
                    alPresionar: () {
                      _navegarADirectorio(subcarpeta.ruta);
                    },
                    alRenombrar: () => _renombrarCarpeta(subcarpeta),
                    alPegarAqui: () => _pegarEnDirectorio(subcarpeta.ruta),
                  );
                },
              ),

            // 2. LISTA DE VIDEOS EN EL NIVEL ACTUAL (SliverFixedExtentList para O(1) layout)
            if (videos.isNotEmpty)
              SliverFixedExtentList(
                itemExtent: 86,
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final video = videos[index];
                    final seleccionado = _rutasSeleccionadas.contains(
                      video.ruta,
                    );
                    return TarjetaVideo(
                      key: ValueKey(video.ruta),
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
                          listaReproduccion: videos,
                          indiceInicial: index,
                        );
                        await ServicioPreferencias.enriquecerVideosConProgreso(
                          videos,
                        );
                        if (mounted) {
                          setState(() {});
                          widget.alActualizar();
                        }
                      },
                      alAlternarFavorito: () {
                        if (mounted) {
                          setState(() {});
                          widget.alActualizar();
                        }
                      },
                      alActualizar: () {
                        if (mounted) {
                          setState(() {});
                          widget.alActualizar();
                        }
                      },
                    );
                  },
                  childCount: videos.length,
                ),
              ),

            SliverToBoxAdapter(
              child: SizedBox(
                height: 80 + MediaQuery.paddingOf(context).bottom,
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  /// Vista alternativa para mostrar todas las carpetas globales.
  Widget _construirVistaTodasLasCarpetas() {
    if (widget.carpetasGlobales.isEmpty) {
      return const Center(
        child: Text(
          'No se encontraron carpetas con videos',
          style: TextStyle(color: ColoresApp.textoSecundario),
        ),
      );
    }

    return RefreshIndicator(
      color: ColoresApp.acentoPrimario,
      backgroundColor: ColoresApp.fondoSecundario,
      onRefresh: widget.alRefrescar,
      child: EnvoltorioBarraIndiceAlfabetico(
        nombres: _nombresIndiceGlobales,
        scrollController: _scrollControllerTodas,
        calcularOffsetParaIndice: (idx) => 8.0 + (idx * 71.0),
        child: Scrollbar(
          controller: _scrollControllerTodas,
          interactive: true,
          radius: const Radius.circular(6),
          thickness: 4,
          child: ListView.builder(
            controller: _scrollControllerTodas,
            cacheExtent: 550,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: EdgeInsets.only(
              top: 8,
              bottom: 80 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: widget.carpetasGlobales.length,
            itemBuilder: (context, index) {
              final carpeta = widget.carpetasGlobales[index];
              return TarjetaCarpeta(
                key: ValueKey(carpeta.ruta),
                carpeta: carpeta,
                alPresionar: () {
                  unawaited(_navegarADirectorio(carpeta.ruta));
                },
                alRenombrar: () => _renombrarCarpeta(carpeta),
                alPegarAqui: () => _pegarEnDirectorio(carpeta.ruta),
              );
            },
          ),
        ),
      ),
    );
  }
}
