import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constantes/colores_app.dart';
import '../modelos/modelo_carpeta_video.dart';
import '../modelos/modelo_config_glassmorphism.dart';
import '../modelos/modelo_orden_videos.dart';
import '../modelos/modelo_video.dart';
import '../servicios/servicio_almacenamiento_video.dart';
import '../servicios/servicio_gestor_archivos.dart';
import '../servicios/servicio_permisos.dart';
import '../servicios/servicio_preferencias.dart';
import '../servicios/servicio_actualizador.dart';
import '../widgets/dialogo_actualizacion.dart';
import '../widgets/micro_interacciones.dart';
import '../widgets/modal_opacidad_paneles.dart';
import '../widgets/modal_orden_videos.dart';
import '../widgets/superficie_glass.dart';
import '../modulos/pip/envoltorio_pip_scaffold.dart';
import '../modulos/pip/gestor_pip_global.dart';
import '../modulos/telegram/boton_bandeja_telegram.dart';
import '../modulos/telegram/modal_video_compartido.dart';
import '../modulos/telegram/modelo_video_compartido.dart';
import '../modulos/telegram/pantalla_bandeja_telegram.dart';
import '../modulos/telegram/servicio_bandeja_telegram.dart';
import '../modulos/telegram/servicio_compartido_nativo.dart';
import 'pantalla_reproductor.dart';
import 'pestanas/pestana_ajustes.dart';
import 'pestanas/pestana_carpetas.dart';
import 'pestanas/pestana_recientes.dart';
import 'pestanas/pestana_todos_los_videos.dart';

/// Pantalla principal con navegación por pestañas y persistencia de memoria (cero recargas al salir de un video).
class PantallaPrincipal extends StatefulWidget {
  const PantallaPrincipal({super.key});

  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal>
    with WidgetsBindingObserver {
  final ValueNotifier<int> _indicePestanaNotifier = ValueNotifier<int>(1); // Iniciar por defecto en "Videos"
  int get _indicePestana => _indicePestanaNotifier.value;
  bool _estaCargando = true;
  bool _estaActualizando = false;
  bool _tienePermiso = false;

  List<ModeloVideo> _todosLosVideos = [];
  List<ModeloVideo> _videosRecientes = [];
  List<ModeloCarpetaVideo> _carpetasVideos = [];

  // Controlador para transición fluida y deslizable entre pestañas a 144Hz
  late final PageController _controladorPaginas = PageController(
    initialPage: _indicePestanaNotifier.value,
  );
  late final Listenable _listenableFab = Listenable.merge([
    GestorPipGlobal.instancia.estadoPip,
    _indicePestanaNotifier,
  ]);

  // Claves para controlar la navegación interna y el scroll-to-top de cada pestaña
  final GlobalKey<PestanaRecientesState> _clavePestanaRecientes =
      GlobalKey<PestanaRecientesState>();
  final GlobalKey<PestanaTodosLosVideosState> _clavePestanaVideos =
      GlobalKey<PestanaTodosLosVideosState>();
  final GlobalKey<PestanaCarpetasState> _clavePestanaCarpetas =
      GlobalKey<PestanaCarpetasState>();
  final GlobalKey<PestanaAjustesState> _clavePestanaAjustes =
      GlobalKey<PestanaAjustesState>();

  // Control de doble toque para salir de la app
  DateTime? _ultimoToqueAtras;

  // Timer para comprobar actualizaciones de forma desacoplada y segura
  Timer? _timerActualizacion;

  // Control para recibir videos compartidos desde Telegram sin apilar modales
  bool _modalCompartidoAbierto = false;
  LoteCompartidoRecibido? _loteCompartidoEnCola;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ServicioPreferencias.versionProgreso.addListener(_alCambiarProgresoGlobal);
    ServicioGestorArchivos.versionArchivos.addListener(
      _alCambiarArchivosGlobal,
    );
    _verificarPermisosYRecargar();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _verificarActualizacionesSilencioso();
      unawaited(
        ServicioCompartidoNativo.inicializar(
          alRecibir: _alRecibirVideosCompartidos,
        ),
      );
      unawaited(ServicioBandejaTelegram.escanearBandeja());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ServicioCompartidoNativo.desvincularListener();
    ServicioPreferencias.versionProgreso.removeListener(
      _alCambiarProgresoGlobal,
    );
    ServicioGestorArchivos.versionArchivos.removeListener(
      _alCambiarArchivosGlobal,
    );
    _timerActualizacion?.cancel();
    _controladorPaginas.dispose();
    _indicePestanaNotifier.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(
        ServicioBandejaTelegram.escanearBandeja(
          videosBiblioteca: _todosLosVideos,
        ),
      );
      final esRutaActual = ModalRoute.of(context)?.isCurrent ?? false;
      if (esRutaActual) {
        unawaited(_actualizarProgresoEnMemoria());
      }
    }
  }

  void _alCambiarProgresoGlobal() {
    if (!mounted) return;
    // Evitar rebuilds innecesarios en segundo plano mientras el reproductor
    // a pantalla completa está encima (mantiene 144Hz limpios).
    final esRutaActual = ModalRoute.of(context)?.isCurrent ?? false;
    if (esRutaActual) {
      unawaited(_actualizarProgresoEnMemoria());
    }
  }

  void _alCambiarArchivosGlobal() {
    if (!mounted) return;
    unawaited(_cargarVideos(forzarLimpiezaCache: true));
  }

  Future<void> _verificarPermisosYRecargar() async {
    // 0. Leer en paralelo el orden predeterminado, caché instantáneo (<50ms) y
    // permisos de almacenamiento para evitar esperas secuenciales en el arranque.
    unawaited(ServicioPreferencias.cargarPreferenciasAvanzadas());
    final inicio = await Future.wait<Object?>([
      ServicioPreferencias.obtenerCriterioOrdenVideos(),
      ServicioPreferencias.obtenerCacheBiblioteca(),
      ServicioPermisos.tienePermisosAlmacenamiento(),
    ]);
    final criterioOrden = inicio[0] as CriterioOrdenVideos;
    final videosEnCache = inicio[1] as List<ModeloVideo>;
    final tienePermisoInicial = inicio[2] as bool;

    // 1. Pintar caché instantáneo (< 50ms) para que la pantalla NUNCA se quede en blanco
    if (videosEnCache.isNotEmpty && mounted) {
      OrdenadorVideos.ordenarVideos(videosEnCache, criterioOrden);
      final carpetasEnCache =
          ServicioAlmacenamientoVideo.agruparVideosPorCarpeta(
            videosEnCache,
            criterioOrden: criterioOrden,
          );
      final recientesEnCache =
          await ServicioAlmacenamientoVideo.obtenerVideosContinuarViendo(
            videosEnCache,
          );
      if (!mounted) return;
      setState(() {
        _todosLosVideos = videosEnCache;
        _carpetasVideos = carpetasEnCache;
        _videosRecientes = recientesEnCache;
        _estaCargando = false;
      });
    } else if (mounted) {
      setState(() {
        _estaCargando = true;
      });
    }

    if (!mounted) return;

    if (tienePermisoInicial) {
      _tienePermiso = true;
      await _cargarVideos();
    } else {
      final solicitado =
          await ServicioPermisos.solicitarPermisosAlmacenamiento();
      if (!mounted) return;
      _tienePermiso = solicitado;
      if (solicitado) {
        await _cargarVideos();
      } else {
        setState(() {
          _estaCargando = false;
        });
      }
    }
  }

  /// Escaneo completo de almacenamiento (actualiza en background si ya había caché).
  Future<void> _cargarVideos({bool forzarLimpiezaCache = false}) async {
    if (_estaActualizando) return;

    setState(() {
      _estaCargando = _todosLosVideos.isEmpty;
      _estaActualizando = true;
    });

    if (forzarLimpiezaCache) {
      ServicioAlmacenamientoVideo.limpiarCache();
    }

    try {
      final videos = await ServicioAlmacenamientoVideo.escanearTodosLosVideos();
      unawaited(
        ServicioBandejaTelegram.escanearBandeja(videosBiblioteca: videos),
      );
      final sinCambios = !forzarLimpiezaCache &&
          _bibliotecaEquivalente(_todosLosVideos, videos);
      if (sinCambios) {
        if (!mounted) return;
        setState(() {
          _estaCargando = false;
          _estaActualizando = false;
        });
        return;
      }

      final carpetas = ServicioAlmacenamientoVideo.agruparVideosPorCarpeta(
        videos,
      );
      final recientes =
          await ServicioAlmacenamientoVideo.obtenerVideosContinuarViendo(
            videos,
          );

      if (!mounted) return;
      setState(() {
        _todosLosVideos = videos;
        _carpetasVideos = carpetas;
        _videosRecientes = recientes;
        _estaCargando = false;
        _estaActualizando = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _estaCargando = false;
        _estaActualizando = false;
      });
    }
  }

  bool _bibliotecaEquivalente(
    List<ModeloVideo> actual,
    List<ModeloVideo> nueva,
  ) {
    if (actual.length != nueva.length) return false;
    for (var i = 0; i < actual.length; i++) {
      final a = actual[i];
      final b = nueva[i];
      if (a.ruta != b.ruta ||
          a.tamanoBytes != b.tamanoBytes ||
          a.posicionGuardadaMs != b.posicionGuardadaMs ||
          a.estaCompletado != b.estaCompletado ||
          a.esFavorito != b.esFavorito) {
        return false;
      }
    }
    return true;
  }

  /// Actualización instantánea en memoria sin pantalla de carga (se usa al salir de un video o cambiar favoritos/completados).
  Future<void> _actualizarProgresoEnMemoria() async {
    try {
      await ServicioPreferencias.esperarEscriturasPendientes();
      await ServicioPreferencias.enriquecerVideosConProgreso(_todosLosVideos);
      final recientes =
          await ServicioAlmacenamientoVideo.obtenerVideosContinuarViendo(
            _todosLosVideos,
          );
      if (mounted) {
        setState(() {
          _videosRecientes = recientes;
        });
      }
    } catch (_) {}
  }

  Future<void> _abrirSelectorManual() async {
    final video = await ServicioAlmacenamientoVideo.seleccionarVideoManual();
    if (video != null && mounted) {
      await PantallaReproductor.abrir(
        context,
        video,
        listaReproduccion: [video],
        indiceInicial: 0,
      );
      _actualizarProgresoEnMemoria();
    }
  }

  /// Reanuda instantáneamente el último video en progreso desde cualquier pestaña.
  Future<void> _reanudarUltimoVideo() async {
    if (_videosRecientes.isEmpty || !mounted) return;
    unawaited(HapticFeedback.selectionClick());
    final ultimo = _videosRecientes.first;
    await PantallaReproductor.abrir(
      context,
      ultimo,
      listaReproduccion: _videosRecientes,
      indiceInicial: 0,
    );
    if (mounted) {
      unawaited(_actualizarProgresoEnMemoria());
    }
  }

  Future<void> _refrescarBibliotecaForzado() {
    return _cargarVideos(forzarLimpiezaCache: true);
  }

  void _irACarpetas() {
    _seleccionarPestana(2);
  }

  /// Abre el apartado dedicado de la Bandeja de Telegram.
  void _abrirBandejaTelegram() {
    if (!mounted) return;
    unawaited(
      PantallaBandejaTelegram.abrir(
        context,
        carpetasBiblioteca: _carpetasVideos,
        alCambiarBiblioteca: () {
          unawaited(_cargarVideos(forzarLimpiezaCache: true));
        },
      ),
    );
  }

  /// Gestiona videos recibidos mediante "Compartir → Reproductor MP4" o "Abrir con".
  void _alRecibirVideosCompartidos(LoteCompartidoRecibido lote) {
    if (!mounted || lote.videos.isEmpty) return;
    if (_modalCompartidoAbierto) {
      _loteCompartidoEnCola = lote;
      return;
    }
    unawaited(_procesarLoteCompartido(lote));
  }

  Future<void> _procesarLoteCompartido(LoteCompartidoRecibido lote) async {
    _modalCompartidoAbierto = true;
    try {
      // Si Android envió ACTION_VIEW (Abrir con Reproductor MP4), reproducir directo
      if (lote.esReproduccionDirecta && lote.esUnico) {
        final modelo = await ServicioCompartidoNativo.prepararParaReproducir(
          lote.videos.first,
        );
        if (modelo != null && mounted) {
          await PantallaReproductor.abrir(
            context,
            modelo,
            listaReproduccion: [modelo],
            indiceInicial: 0,
          );
          if (mounted) unawaited(_actualizarProgresoEnMemoria());
        }
        return;
      }

      if (!mounted) return;
      final resultado = await ModalVideoCompartido.mostrar(
        context,
        lote: lote,
        carpetasBiblioteca: _carpetasVideos,
      );
      if (!mounted || resultado == null) return;

      if (resultado.soloReproducir &&
          resultado.videoTemporalParaReproducir != null) {
        final temp = resultado.videoTemporalParaReproducir!;
        await PantallaReproductor.abrir(
          context,
          temp,
          listaReproduccion: [temp],
          indiceInicial: 0,
        );
        if (mounted) unawaited(_actualizarProgresoEnMemoria());
        return;
      }

      if (resultado.guardado) {
        final rutaPrincipal = resultado.rutasGuardadas.isNotEmpty
            ? resultado.rutasGuardadas.first
            : null;
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: ColoresApp.acentoVerde,
                  size: 19,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    resultado.mensaje ?? 'Video guardado en tu biblioteca',
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  ),
                ),
              ],
            ),
            action: rutaPrincipal != null
                ? SnackBarAction(
                    label: 'Ver ahora',
                    textColor: ColoresApp.acentoSecundario,
                    onPressed: () {
                      unawaited(_reproducirRutaGuardada(rutaPrincipal));
                    },
                  )
                : null,
            duration: const Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: ColoresApp.bordeElevado),
            ),
            backgroundColor: ColoresApp.fondoTarjetaElevada,
          ),
        );
      }
    } finally {
      _modalCompartidoAbierto = false;
      final enCola = _loteCompartidoEnCola;
      _loteCompartidoEnCola = null;
      if (enCola != null && mounted) {
        unawaited(_procesarLoteCompartido(enCola));
      }
    }
  }

  Future<void> _reproducirRutaGuardada(String ruta) async {
    final archivo = File(ruta);
    if (!await archivo.exists() || !mounted) return;
    final video = await ModeloVideo.desdeArchivoAsync(archivo);
    if (!mounted) return;
    await PantallaReproductor.abrir(
      context,
      video,
      listaReproduccion: [video],
      indiceInicial: 0,
    );
    if (mounted) {
      unawaited(_actualizarProgresoEnMemoria());
    }
  }

  String _subtituloContextual(int indice) {
    return switch (indice) {
      0 => _videosRecientes.isNotEmpty
          ? 'Inicio · ${_videosRecientes.length} en progreso'
          : 'Inicio · Tu cine personal',
      1 => 'Biblioteca · ${_todosLosVideos.length} ${_todosLosVideos.length == 1 ? 'video' : 'videos'}',
      2 => 'Carpetas · ${_carpetasVideos.length} ${_carpetasVideos.length == 1 ? 'colección' : 'colecciones'}',
      _ => 'Ajustes · Preferencias',
    };
  }

  /// Cambia de pestaña con animación suave o vuelve al inicio si ya estaba seleccionada.
  void _seleccionarPestana(int idx) {
    final actual = _indicePestana;
    if (idx == actual) {
      unawaited(HapticFeedback.selectionClick());
      if (idx == 0) {
        _clavePestanaRecientes.currentState?.irAlInicio();
      } else if (idx == 1) {
        _clavePestanaVideos.currentState?.irAlInicio();
      } else if (idx == 2) {
        _clavePestanaCarpetas.currentState?.irAlInicio();
      } else if (idx == 3) {
        _clavePestanaAjustes.currentState?.irAlInicio();
      }
      return;
    }

    final distancia = (idx - actual).abs();
    unawaited(HapticFeedback.selectionClick());
    // Actualizar solo los oyentes puntuales (AppBar, NavigationBar, FAB) sin reconstruir el PageView.
    _indicePestanaNotifier.value = idx;
    if (_controladorPaginas.hasClients) {
      if (distancia > 1) {
        // Evitar renderizar pestañas intermedias pesadas al saltar varias pestañas
        _controladorPaginas.jumpToPage(idx);
      } else {
        unawaited(
          _controladorPaginas.animateToPage(
            idx,
            duration: const Duration(milliseconds: 210),
            curve: Curves.easeOutCubic,
          ),
        );
      }
    }
  }

  /// Manejo inteligente del botón de retroceso (Atrás) de Android.
  void _manejarRetroceso(bool didPop) {
    if (didPop) return;

    // 0. Si el mini-reproductor está activo, cerrarlo primero antes de salir
    if (GestorPipGlobal.instancia.estaMinimizado) {
      GestorPipGlobal.instancia.cerrar();
      return;
    }

    // 1. Si estamos en la pestaña Videos con selección múltiple activa, cancelarla primero
    if (_indicePestana == 1) {
      final seCanceloSeleccion =
          _clavePestanaVideos.currentState?.cancelarSeleccionSiActiva() ??
          false;
      if (seCanceloSeleccion) {
        return;
      }
    }

    // 1.5 Si estamos en la pestaña Carpetas, retroceder dentro de las subcarpetas/series/temporadas
    if (_indicePestana == 2) {
      final seManejoInternamente =
          _clavePestanaCarpetas.currentState?.retrocederSiEsPosible() ?? false;
      if (seManejoInternamente) {
        return;
      }
    }

    // 2. Si estamos en otra pestaña ("Carpetas" o "Continuar" en su raíz), volver a la pestaña de "Videos"
    if (_indicePestana != 1) {
      _seleccionarPestana(1);
      return;
    }

    // 3. Si ya estamos en la pestaña raíz de "Videos", pedir confirmación de doble toque para no salir accidentalmente
    final ahora = DateTime.now();
    if (_ultimoToqueAtras == null ||
        ahora.difference(_ultimoToqueAtras!) > const Duration(seconds: 2)) {
      _ultimoToqueAtras = ahora;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.info_outline_rounded, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Text(
                'Presiona atrás nuevamente para salir',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
            ],
          ),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: ColoresApp.bordeSutil, width: 1),
          ),
          backgroundColor: ColoresApp.fondoTarjeta,
        ),
      );
      return;
    }

    // Salir limpiamente si presionó 2 veces
    SystemNavigator.pop();
  }

  /// Abre la ventana emergente para calibrar la opacidad del fondo de los paneles del reproductor.
  Future<void> _calibrarOpacidadPaneles() async {
    await ServicioPreferencias.obtenerOpacidadPaneles();
    if (!mounted) return;
    await ModalOpacidadPaneles.mostrar(context);
  }

  /// Permite establecer el filtro de ordenación predeterminado desde el menú superior.
  Future<void> _elegirOrdenPredeterminado() async {
    final criterioActual = ServicioPreferencias.criterioOrdenNotifier.value;
    final seleccionado = await ModalOrdenVideos.mostrar(
      context,
      criterioActual: criterioActual,
      titulo: 'Orden predeterminado',
    );
    if (seleccionado != null && seleccionado != criterioActual) {
      await ServicioPreferencias.guardarCriterioOrdenVideos(seleccionado);
    }
  }

  /// Comprobación silenciosa de actualizaciones al abrir la app.
  void _verificarActualizacionesSilencioso() {
    _timerActualizacion?.cancel();
    _timerActualizacion = Timer(const Duration(seconds: 2), () async {
      if (!mounted) return;
      final info = await ServicioActualizador.verificarActualizacion();
      if (info != null && info.hayNuevaVersion && mounted) {
        await DialogoActualizacion.mostrar(context, info: info);
      }
    });
  }

  /// Comprobación manual forzada desde el menú de opciones.
  Future<void> _buscarActualizacionesManual() async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
            SizedBox(width: 12),
            Text(
              'Buscando actualizaciones en GitHub...',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: ColoresApp.bordeSutil, width: 1),
        ),
        backgroundColor: ColoresApp.fondoTarjeta,
      ),
    );

    final info = await ServicioActualizador.verificarActualizacion(forzar: true);
    if (!mounted) return;

    if (info != null && info.hayNuevaVersion) {
      await DialogoActualizacion.mostrar(context, info: info);
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_outline_rounded,
                color: ColoresApp.acentoVerde,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  info == null
                      ? 'No hay actualizaciones disponibles.'
                      : 'Tienes la versión más reciente (v${info.versionActual}).',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: ColoresApp.bordeSutil, width: 1),
          ),
          backgroundColor: ColoresApp.fondoTarjeta,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    if (!_tienePermiso && !_estaCargando) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: ColoresApp.acentoPrimario.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.folder_special_rounded,
                    color: ColoresApp.acentoPrimario,
                    size: 64,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Permiso de Almacenamiento Necesario',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ColoresApp.textoPrincipal,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Para reproducir tus películas y series descargadas, necesitamos acceso al almacenamiento de tu dispositivo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ColoresApp.textoSecundario,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 28),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ColoresApp.acentoPrimario,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Icon(
                    Icons.lock_open_rounded,
                    color: ColoresApp.textoSobreAcento,
                  ),
                  label: Text(
                    'Conceder Permiso',
                    style: TextStyle(
                      color: ColoresApp.textoSobreAcento,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: _verificarPermisosYRecargar,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => ServicioPermisos.abrirAjustesApp(),
                  child: const Text(
                    'Abrir Ajustes del Sistema',
                    style: TextStyle(color: ColoresApp.textoSecundario),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final duracionUi = duracionAnimacionSegura(
      context,
      const Duration(milliseconds: 200),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) => _manejarRetroceso(didPop),
      child: EnvoltorioPipScaffold(
        child: Scaffold(
          extendBody: true,
          appBar: AppBar(
            toolbarHeight: 62,
            title: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        ColoresApp.acentoSecundario,
                        ColoresApp.acentoPrimario,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                      width: 0.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: ColoresApp.acentoPrimario.withValues(
                          alpha: 0.28,
                        ),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(7.5),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: ColoresApp.textoSobreAcento,
                      size: 19,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Reproductor MP4',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ColoresApp.textoPrincipal,
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                          letterSpacing: 0.1,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 1),
                      ValueListenableBuilder<int>(
                        valueListenable: _indicePestanaNotifier,
                        builder: (context, indice, _) {
                          final subtitulo = _subtituloContextual(indice);
                          return AnimatedSwitcher(
                            duration: duracionUi,
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, anim) {
                              return FadeTransition(
                                opacity: anim,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.25),
                                    end: Offset.zero,
                                  ).animate(anim),
                                  child: child,
                                ),
                              );
                            },
                            child: Align(
                              key: ValueKey(subtitulo),
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                subtitulo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: ColoresApp.textoSecundario,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              ValueListenableBuilder<int>(
                valueListenable: _indicePestanaNotifier,
                builder: (context, indice, _) {
                  final mostrarReanudarRapido =
                      _videosRecientes.isNotEmpty &&
                      (indice == 1 || indice == 2);
                  return AnimatedSwitcher(
                    duration: duracionUi,
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.9, end: 1.0).animate(anim),
                        child: child,
                      ),
                    ),
                    child: mostrarReanudarRapido
                        ? Padding(
                            key: const ValueKey('btn_reanudar_rapido'),
                            padding: const EdgeInsetsDirectional.only(end: 4),
                            child: EfectoPresionSuave(
                              escalaPresionado: 0.94,
                              child: Tooltip(
                                message:
                                    'Reanudar: ${_videosRecientes.first.nombreSinExtension}',
                                child: Material(
                                  color: ColoresApp.acentoPrimario.withValues(
                                    alpha: 0.16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    side: BorderSide(
                                      color: ColoresApp.acentoSecundario
                                          .withValues(alpha: 0.42),
                                      width: 1,
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: _reanudarUltimoVideo,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 6,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.play_arrow_rounded,
                                            color: ColoresApp.acentoSecundario,
                                            size: 16,
                                          ),
                                          const SizedBox(width: 4),
                                          const Text(
                                            'Reanudar',
                                            style: TextStyle(
                                              color: ColoresApp.textoPrincipal,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(key: ValueKey('sin_reanudar')),
                  );
                },
              ),
              BotonBandejaTelegram(alPresionar: _abrirBandejaTelegram),
              if (_estaActualizando)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.1,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        ColoresApp.acentoSecundario,
                      ),
                    ),
                  ),
                )
              else
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 22),
                  color: ColoresApp.textoSecundario,
                  tooltip: 'Actualizar biblioteca',
                  onPressed: () {
                    unawaited(HapticFeedback.selectionClick());
                    unawaited(_cargarVideos(forzarLimpiezaCache: true));
                  },
                ),
              const SizedBox(width: 4),
            ],
          ),
          body: _estaCargando
              ? Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      ColoresApp.acentoPrimario,
                    ),
                  ),
                )
              : PageView(
                  controller: _controladorPaginas,
                  physics: const BouncingScrollPhysics(),
                  onPageChanged: (idx) {
                    if (_indicePestana != idx) {
                      unawaited(HapticFeedback.selectionClick());
                      // Sin setState en PantallaPrincipal: el PageView y sus pestañas
                      // no se reconstruyen en mitad del swipe a 144Hz.
                      _indicePestanaNotifier.value = idx;
                    }
                  },
                  children: [
                    PestanaRecientes(
                      key: _clavePestanaRecientes,
                      videosRecientes: _videosRecientes,
                      todosLosVideos: _todosLosVideos,
                      alActualizar: _actualizarProgresoEnMemoria,
                    ),
                    PestanaTodosLosVideos(
                      key: _clavePestanaVideos,
                      videos: _todosLosVideos,
                      alRefrescar: _refrescarBibliotecaForzado,
                      alActualizar: _actualizarProgresoEnMemoria,
                      alIrACarpetas: _irACarpetas,
                    ),
                    PestanaCarpetas(
                      key: _clavePestanaCarpetas,
                      carpetasGlobales: _carpetasVideos,
                      alRefrescar: _refrescarBibliotecaForzado,
                      alActualizar: _actualizarProgresoEnMemoria,
                    ),
                    PestanaAjustes(
                      key: _clavePestanaAjustes,
                      alElegirOrdenPredeterminado: _elegirOrdenPredeterminado,
                      alCalibrarOpacidadPaneles: _calibrarOpacidadPaneles,
                      alBuscarActualizaciones: _buscarActualizacionesManual,
                    ),
                  ],
                ),
          floatingActionButton: ListenableBuilder(
            listenable: _listenableFab,
            builder: (context, child) {
              final visible =
                  _indicePestana != 3 &&
                  GestorPipGlobal.instancia.estadoPip.value !=
                      EstadoPip.minimizadoInApp;
              return _TransicionVisibilidadFab(
                visible: visible,
                duracion: duracionUi,
                child: child!,
              );
            },
            child: EfectoPresionSuave(
              escalaPresionado: 0.92,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      ColoresApp.acentoSecundario,
                      ColoresApp.acentoPrimario,
                    ],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.28),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: ColoresApp.acentoPrimario.withValues(alpha: 0.34),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: FloatingActionButton(
                  elevation: 0,
                  highlightElevation: 0,
                  backgroundColor: Colors.transparent,
                  foregroundColor: ColoresApp.textoSobreAcento,
                  shape: const CircleBorder(),
                  tooltip: 'Abrir archivo de video',
                  onPressed: _abrirSelectorManual,
                  child: const Icon(Icons.folder_open_rounded, size: 23),
                ),
              ),
            ),
          ),
          bottomNavigationBar: ValueListenableBuilder<ConfigGlassmorphism>(
            valueListenable: ServicioPreferencias.configGlassmorphismNotifier,
            builder: (context, configGlass, child) {
              return SuperficieGlass(
                configOverride: configGlass,
                borderRadius: BorderRadius.zero,
                recortarContenido: false,
                colorTinte: ColoresApp.fondoSecundario,
                multiplicadorTinte: 1.05,
                bordeActivo: Border(
                  top: BorderSide(
                    color: Colors.white.withValues(
                      alpha: configGlass.opacidadBorde,
                    ),
                    width: 0.9,
                  ),
                ),
                colorRespaldo: ColoresApp.fondoSecundario,
                bordeRespaldo: const Border(
                  top: BorderSide(color: ColoresApp.bordeSutil, width: 0.8),
                ),
                child: child!,
              );
            },
            child: ValueListenableBuilder<int>(
              valueListenable: _indicePestanaNotifier,
              builder: (context, indiceActivo, _) {
                return NavigationBar(
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  selectedIndex: indiceActivo,
                  onDestinationSelected: _seleccionarPestana,
                  destinations: [
                    NavigationDestination(
                      icon: Badge(
                        isLabelVisible: _videosRecientes.isNotEmpty,
                        label: Text('${_videosRecientes.length}'),
                        backgroundColor: ColoresApp.acentoPrimario,
                        textColor: ColoresApp.textoSobreAcento,
                        child: const Icon(Icons.home_outlined),
                      ),
                      selectedIcon: Badge(
                        isLabelVisible: _videosRecientes.isNotEmpty,
                        label: Text('${_videosRecientes.length}'),
                        backgroundColor: ColoresApp.acentoPrimario,
                        textColor: ColoresApp.textoSobreAcento,
                        child: Icon(
                          Icons.home_rounded,
                          color: ColoresApp.acentoSecundario,
                        ),
                      ),
                      label: 'Inicio',
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.video_library_outlined),
                      selectedIcon: Icon(
                        Icons.video_library_rounded,
                        color: ColoresApp.acentoSecundario,
                      ),
                      label: 'Videos',
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.folder_outlined),
                      selectedIcon: Icon(
                        Icons.folder_rounded,
                        color: ColoresApp.acentoSecundario,
                      ),
                      label: 'Carpetas',
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.tune_outlined),
                      selectedIcon: Icon(
                        Icons.tune_rounded,
                        color: ColoresApp.acentoSecundario,
                      ),
                      label: 'Ajustes',
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Transición del FAB en GPU usando [FadeTransition] + [ScaleTransition]
/// (sin [AnimatedOpacity] / `saveLayer` por fotograma).
class _TransicionVisibilidadFab extends StatefulWidget {
  final bool visible;
  final Duration duracion;
  final Widget child;

  const _TransicionVisibilidadFab({
    required this.visible,
    required this.duracion,
    required this.child,
  });

  @override
  State<_TransicionVisibilidadFab> createState() =>
      _TransicionVisibilidadFabState();
}

class _TransicionVisibilidadFabState extends State<_TransicionVisibilidadFab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duracion,
    value: widget.visible ? 1.0 : 0.0,
  );
  late final Animation<double> _curva = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  late final Animation<double> _escala = Tween<double>(
    begin: 0.72,
    end: 1.0,
  ).animate(_curva);

  @override
  void didUpdateWidget(covariant _TransicionVisibilidadFab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duracion != widget.duracion) {
      _controller.duration = widget.duracion;
    }
    if (oldWidget.visible != widget.visible) {
      if (widget.duracion == Duration.zero) {
        _controller.value = widget.visible ? 1.0 : 0.0;
      } else if (widget.visible) {
        unawaited(_controller.forward());
      } else {
        unawaited(_controller.reverse());
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !widget.visible,
      child: FadeTransition(
        opacity: _curva,
        child: ScaleTransition(
          scale: _escala,
          child: widget.child,
        ),
      ),
    );
  }
}
