import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:volume_controller/volume_controller.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../constantes/colores_app.dart';
import '../modelos/modelo_aviso_siguiente_video.dart';
import '../modelos/modelo_capitulo_video.dart';
import '../modelos/modelo_config_pistas_video.dart';
import '../modelos/modelo_estilo_subtitulos.dart';
import '../modelos/modelo_opciones_reproduccion.dart';
import '../modelos/modelo_orden_videos.dart';
import '../modelos/modelo_pista_media.dart';
import '../modelos/modelo_video.dart';
import '../servicios/acumulador_salto_rapido.dart';
import '../servicios/logica_acople_zoom.dart';
import '../servicios/logica_amplificador_audio.dart';
import '../servicios/logica_modo_noche_audio.dart';
import '../servicios/logica_persistencia_pistas.dart';
import '../servicios/logica_reanudacion_video.dart';
import '../servicios/piscina_reproductor.dart';
import '../servicios/servicio_almacenamiento_video.dart';
import '../servicios/servicio_duracion_video.dart';
import '../servicios/servicio_miniaturas_video.dart';
import '../servicios/servicio_preferencias.dart';
import '../widgets/dialogo_informacion_video.dart';
import '../widgets/superficie_glass.dart';
import '../widgets/reproductor/aviso_siguiente_video.dart';
import '../widgets/reproductor/boton_saltar_capitulo.dart';
import '../widgets/reproductor/capa_subtitulos_estilizados.dart';
import '../widgets/reproductor/carrusel_mas_videos_reproductor.dart';
import '../widgets/reproductor/controles_reproductor.dart';
import '../widgets/reproductor/fondo_difuminado_video.dart';
import '../widgets/reproductor/hoja_playlist_reproductor.dart';
import '../widgets/reproductor/indicador_gesto_osd.dart';
import '../widgets/reproductor/modal_amplificador_audio.dart';
import '../widgets/reproductor/modal_aspecto.dart';
import '../widgets/reproductor/modal_capitulos.dart';
import '../widgets/reproductor/modal_pistas_audio_subtitulos.dart';
import '../widgets/reproductor/modal_sincronizacion_pistas.dart';
import '../widgets/reproductor/modal_temporizador_apagado.dart';
import '../widgets/reproductor/modal_velocidad.dart';
import '../modulos/pip/gestor_pip_global.dart';
import '../modulos/pip/servicio_pip_nativo.dart';
import '../widgets/reproductor/overlay_reproduccion_automatica.dart';
import '../widgets/reproductor/vista_previa_scrubber.dart';

/// Pantalla del reproductor de video con soporte universal y transición suave sin distorsión al salir.
class PantallaReproductor extends StatefulWidget {
  final ModeloVideo video;
  final List<ModeloVideo>? listaReproduccion;
  final int? indiceInicial;
  final Player? reproductorExistente;
  final VideoController? controladorExistente;

  const PantallaReproductor({
    super.key,
    required this.video,
    this.listaReproduccion,
    this.indiceInicial,
    this.reproductorExistente,
    this.controladorExistente,
  });

  /// Future del último guardado de progreso o completado en SharedPreferences al salir
  static Future<void>? ultimoGuardadoFuture;

  /// Identifica errores no fatales emitidos por `libmpv` al inicializar o cambiar
  /// filtros opcionales (`af` / `lavfi`) para nunca interrumpir la reproducción.
  static bool esErrorFiltroNoFatal(String error) {
    final lower = error.toLowerCase();
    return lower.contains('audio filter') ||
        lower.contains('changing filters failed') ||
        lower.contains('filter failed to initialize') ||
        lower.contains('parsing the filter graph failed') ||
        lower.contains('filter init') ||
        lower.contains('lavfi') ||
        lower.contains('af_');
  }

  /// Abre el reproductor y restaura la interfaz después de revelar la biblioteca.
  static Future<void> abrir(
    BuildContext context,
    ModeloVideo video, {
    List<ModeloVideo>? listaReproduccion,
    int? indiceInicial,
    Player? reproductorExistente,
    VideoController? controladorExistente,
  }) async {
    // Si el PiP estaba activo con otro video, cerramos la sesión previa
    if (GestorPipGlobal.instancia.estaActivo &&
        GestorPipGlobal.instancia.videoActual?.ruta != video.ruta) {
      await GestorPipGlobal.instancia.cerrar();
      if (!context.mounted) return;
    }

    // Reutilizar el reproductor existente del PiP si no se especificó explícitamente
    Player? rep = reproductorExistente;
    VideoController? ctrl = controladorExistente;
    if (rep == null &&
        GestorPipGlobal.instancia.estaActivo &&
        GestorPipGlobal.instancia.videoActual?.ruta == video.ruta) {
      rep = GestorPipGlobal.instancia.reproductor;
      ctrl = GestorPipGlobal.instancia.controladorVideo;
    }

    await Navigator.of(context).push<void>(
      PageRouteBuilder(
        opaque: true,
        pageBuilder: (context, animation, secondaryAnimation) =>
            PantallaReproductor(
              video: video,
              listaReproduccion: listaReproduccion,
              indiceInicial: indiceInicial,
              reproductorExistente: rep,
              controladorExistente: ctrl,
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curva = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curva,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.965, end: 1.0).animate(curva),
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(milliseconds: 120),
        // Al regresar no se mezcla la superficie nativa con la biblioteca.
        reverseTransitionDuration: Duration.zero,
      ),
    );

    // Esperar a que el guardado en SharedPreferences finalice antes de devolver el control a la biblioteca
    if (ultimoGuardadoFuture != null) {
      try {
        await ultimoGuardadoFuture;
      } catch (_) {}
      ultimoGuardadoFuture = null;
    }

    if (!context.mounted) return;
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));

    // El primer frame pertenece completamente a la biblioteca. Solo después se
    // solicita el giro para que sea ella, y no el reproductor, quien se adapte.
    await WidgetsBinding.instance.endOfFrame;
    if (!context.mounted) return;
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  @override
  State<PantallaReproductor> createState() => _PantallaReproductorState();
}

/// Modos de gesto para la desambiguación táctil entre 1 dedo y 2 dedos.
enum _ModoGestoTactil {
  ninguno,
  indeterminado,
  brillo,
  volumen,
  seek,
  panConUnDedo,
  zoomYPaneoMultitactil,
  minimizarDeslizando,
  abrirCarruselVideos,
}

class _PantallaReproductorState extends State<PantallaReproductor>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  late final Player _reproductor;
  late final VideoController _controladorVideo;
  final List<StreamSubscription> _suscripciones = [];
  final ValueNotifier<EstadoProgresoReproductor> _estadoProgreso =
      ValueNotifier(const EstadoProgresoReproductor());
  final ValueNotifier<EstadoReproduccionVideo> _estadoReproduccion =
      ValueNotifier(const EstadoReproduccionVideo());
  final ValueNotifier<int> _segundosRestantesAutoplayNotifier = ValueNotifier(
    5,
  );
  final ValueNotifier<int> _versionOSD = ValueNotifier(0);
  final ValueNotifier<List<CapituloVideo>> _capitulosNotifier = ValueNotifier(
    const [],
  );
  final ValueNotifier<CapituloSaltarActivo?> _capituloSaltarNotifier =
      ValueNotifier(null);
  bool _capitulosConsultadosTrasDuracion = false;
  final ValueNotifier<EstadoPistasReproductor> _estadoPistasNotifier =
      ValueNotifier(const EstadoPistasReproductor(cargando: true));
  bool _pistasConsultadasTrasDuracion = false;
  bool _consultandoPistas = false;
  bool _consultaPistasPendiente = false;
  Timer? _temporizadorReintentoPistas;
  ConfiguracionPistasVideo? _configPistasGuardada;
  bool _subtituloExternoGuardadoExiste = false;
  bool _restauracionAudioResuelta = false;
  bool _restauracionSubtituloResuelta = false;
  bool _reconciliandoPistas = false;
  String? _ultimaSubVisibilityAplicada;
  final Set<String> _rutasSubtitulosExternosCargados = <String>{};

  /// Control reactivo de la opacidad del filtro de atenuación nocturna (sub-cero).
  final ValueNotifier<double> _opacidadFiltroNoche = ValueNotifier(0.0);

  /// Controlador modular para vista previa en tiempo real al arrastrar el scrubber.
  final ControladorVistaPreviaScrubber _controladorVistaPrevia =
      ControladorVistaPreviaScrubber();

  /// Desplazamiento cinemático vertical para minimizar al mini-reproductor estilo YouTube
  final ValueNotifier<double> _offsetDeslizamientoMinimizar = ValueNotifier(0.0);
  AnimationController? _controladorAnimacionMinimizar;
  double _distanciaArrastreCarrusel = 0.0;
  bool _carruselAbiertoEnGesto = false;

  // Video actual y playlist
  late ModeloVideo _videoActual;
  late List<ModeloVideo> _playlist;
  late int _indiceActual;

  bool _reproductorCreado = false;
  bool _reproductorCedidoAlPip = false;
  bool _estaInicializado = false;
  bool _tieneError = false;
  String _mensajeError = '';
  bool _reintentadoConSoftware = false;
  bool _estaSaliendo = false;
  StreamSubscription<PiPStatus>? _subscripcionPipNativo;
  StreamSubscription<void>? _subscripcionCierrePipNativo;
  Timer? _temporizadorPausaSegundoPlano;

  // Reproducción automática del siguiente video (Autoplay estilo YouTube)
  bool _reproduccionAutomatica = true;
  bool _mostrandoCuentaRegresivaAutoplay = false;
  Timer? _temporizadorAutoplay;
  ModeloVideo? _siguienteVideoAutoplay;

  // Mini aviso "A continuación" con frames aleatorios del siguiente video
  final ValueNotifier<bool> _mostrarAvisoSiguienteNotifier =
      ValueNotifier<bool>(false);
  String? _avisoSiguienteMostradoParaRuta;
  String? _avisoSiguientePrecargadoParaRuta;
  List<Uint8List>? _framesPrecargadosAvisoSiguiente;
  bool _precargandoFramesAviso = false;

  // Estado de interfaz (aislado en ValueNotifier para evitar setState global al mostrar/ocultar HUD)
  final ValueNotifier<bool> _mostrarControlesNotifier = ValueNotifier<bool>(
    true,
  );
  bool get _mostrarControles => _mostrarControlesNotifier.value;
  set _mostrarControles(bool valor) => _mostrarControlesNotifier.value = valor;
  bool _pantallaBloqueada = false;
  bool _mostrarBotonDesbloqueo = false;
  Timer? _temporizadorOcultarControles;
  Timer? _temporizadorOcultarBotonDesbloqueo;
  Timer? _temporizadorSincronizarBarras;
  Timer? _temporizadorRefrescoPistasModal;
  bool _estaEnHorizontal = false;

  // Opciones de reproducción
  double _velocidadActual = 1.0;
  Timer? _temporizadorGuardarVelocidad;
  ModoRelacionAspecto _aspectoActual = ModoRelacionAspecto.ajustar;

  // Velocidad rápida 2x temporal al mantener pulsado (estilo YouTube)
  final ValueNotifier<bool> _velocidadRapida2xActiva = ValueNotifier<bool>(false);
  final ValueNotifier<double> _velocidadRapidaDestino = ValueNotifier<double>(2.0);
  double _velocidadPreviaAlMantener = 1.0;

  // Listenable combinado único para evitar recrear Listenable.merge en cada build()
  late final Listenable _visibilidadControlesListenable = Listenable.merge([
    _mostrarControlesNotifier,
    _velocidadRapida2xActiva,
  ]);

  // Sincronización y retardo
  double _desfaseSubtitulosSegundos = 0.0;
  double _desfaseAudioSegundos = 0.0;

  // Temporizador de apagado
  Timer? _temporizadorApagadoTimer;
  int? _segundosRestantesApagado;
  bool _apagarAlTerminarVideo = false;

  // Bucle A-B
  int? _buclePuntoA;
  int? _buclePuntoB;

  // Gestos multitáctiles: Pinch-to-Zoom (1.0x a 5.0x) y Paneo libre a 144Hz
  final ValueNotifier<Matrix4> _matrizTransformacionZoom =
      ValueNotifier(Matrix4.identity());
  final ValueNotifier<double> _nivelZoomNotifier = ValueNotifier(1.0);
  Offset _offsetActual = Offset.zero;
  double _escalaBasePellizco = 1.0;
  Offset _offsetBasePellizco = Offset.zero;
  Offset _focalInicial = Offset.zero;
  int _ultimoPointerCount = 0;
  _ModoGestoTactil _modoGestoActivo = _ModoGestoTactil.ninguno;
  AnimationController? _controladorAnimacionResetZoom;
  Size _tamanoViewportActual = Size.zero;
  String _etiquetaZoomOSD = '';

  // Estado de gestos táctiles (OSD)
  TipoGestoOSD _tipoGestoActual = TipoGestoOSD.ninguno;
  // Brillo virtual: 0.0 a 1.0 controla hardware; <0.0 activa atenuación extra por software (Modo Noche)
  double _valorBrilloActual = 0.5;
  // Volumen consolidado para el OSD: 0.0..1.0 hardware, >1.0..2.0 amplificador (Boost)
  double _valorVolumenActual = 0.5;
  double _volumenSistemaActual = 0.5;
  double _boostAudioActual = LogicaAmplificadorAudio.boostMinimo;
  bool _boostEnGestoHabilitado = true;
  bool _aplicandoBoostMotor = false;
  double? _boostPendienteMotor;
  double _ultimoVolumenMpvAplicado = 100.0;

  // Transición fluida sin cortes del Modo Noche de audio vía `af-command`
  double _intensidadModoNocheActual = 0.0;
  int _idTransicionModoNoche = 0;
  bool _cadenaModoNocheDisponible = true;
  bool _cadenaModoNocheMontada = false;

  // Búsqueda precisa por deslizamiento horizontal (Seek Gesture)
  double _posicionInicialTouchX = 0.0;
  int _posicionInicialSeekMs = 0;
  int _posicionSeekArrastreMs = 0;
  int _diferenciaSeekSegundos = 0;
  String _tituloCapituloOSD = '';
  int _indiceCapituloOSD = 0;
  Timer? _temporizadorOcultarOSD;

  // Fast-Seeking por Keyframes en arrastre continuo y saltos exactos en ±10s:
  // el primer toque se despacha en 0 ms; toques consecutivos en ráfaga
  // coalescen 80 ms para evitar colisiones en MediaCodec sin perder precisión.
  static const Duration _debounceRafagaSalto = Duration(milliseconds: 80);
  bool _arrastrandoScrubber = false;
  DateTime _ultimoFastSeekTimestamp = DateTime.fromMillisecondsSinceEpoch(0);
  final AcumuladorSaltoRapido _acumuladorSalto = AcumuladorSaltoRapido(
    ventanaAcumulacion: const Duration(milliseconds: 1150),
  );
  final ValueNotifier<bool> _enRafagaSaltoNotifier = ValueNotifier<bool>(false);
  bool _osdSeekEsSaltoRapido = false;
  bool _seekEnVuelo = false;
  int? _seekPendienteMs;
  bool _seekPendienteExacto = false;
  int? _saltoPendienteDespachoMs;
  TapDownDetails? _ultimoDetalleDobleToque;
  Timer? _temporizadorDespachoSalto;
  Timer? _temporizadorFinRafagaSalto;
  Timer? _temporizadorGuardarSeek;

  // Optimización de I/O en disco (Throttling) y control de reanudación fiable
  int _ultimoGuardadoTimestamp = 0;
  int _ultimaPosicionMs = 0;
  int _ultimaPosicionValidaMs = 0;
  int _objetivoReanudacionMs = 0;
  int _idCargaVideo = 0;
  bool _progresoFinalizadoLimpiado = false;
  bool _reanudacionAplicada = false;
  bool _usuarioHizoSeekManual = false;
  bool _estabaReproduciendoMotor = false;

  // Gestión de volumen
  final VolumeController _controladorVolumen = VolumeController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _videoActual = widget.video;
    _playlist =
        widget.listaReproduccion != null && widget.listaReproduccion!.isNotEmpty
        ? List<ModeloVideo>.from(widget.listaReproduccion!)
        : [widget.video];
    _indiceActual =
        widget.indiceInicial ??
        _playlist.indexWhere((v) => v.ruta == widget.video.ruta);
    if (_indiceActual < 0) _indiceActual = 0;

    ServicioPreferencias.obtenerReproduccionAutomatica().then((activa) {
      if (mounted) {
        setState(() {
          _reproduccionAutomatica = activa;
        });
      }
    });
    ServicioPreferencias.obtenerBoostAudioEnGesto().then((habilitado) {
      if (mounted) {
        _boostEnGestoHabilitado = habilitado;
      }
    });
    unawaited(
      ServicioPreferencias.cargarPreferenciasAvanzadas().then((_) {
        if (!mounted || _estaSaliendo || !_reproductorCreado) return;
        unawaited(_aplicarEstiloSubtitulosAlMotor());
        final objetivo =
            ServicioPreferencias.modoNocheAudioNotifier.value ? 1.0 : 0.0;
        if ((_intensidadModoNocheActual - objetivo).abs() >= 0.001) {
          unawaited(
            _aplicarModoNocheAlMotor(
              ServicioPreferencias.modoNocheAudioNotifier.value,
              animado: false,
            ),
          );
        }
      }),
    );
    ServicioPreferencias.estilizadoSubtitulosNotifier.addListener(
      _alCambiarEstilizadoSubtitulosGlobal,
    );
    ServicioPreferencias.modoNocheAudioNotifier.addListener(
      _alCambiarModoNocheGlobal,
    );

    // Escuchar cambios de estado en PiP nativo de Android para ocultar controles o restaurarlos
    _subscripcionPipNativo = ServicioPipNativo.streamEstadoPip.listen((status) {
      if (!mounted) return;
      _temporizadorPausaSegundoPlano?.cancel();
      _temporizadorPausaSegundoPlano = null;

      if (status == PiPStatus.enabled) {
        _mostrarControles = false;
      } else {
        // Al expandir de PiP al reproductor completo, continuar reproduciendo fluidamente
        _mostrarControles = true;
        _reiniciarTemporizadorOcultarControles();
      }
      _sincronizarModoBarrasSistema();
    });

    _subscripcionCierrePipNativo =
        ServicioPipNativo.streamCierrePip.listen((_) {
      if (!mounted) return;
      if (_estaInicializado && _reproductor.state.playing) {
        _reproductor.pause();
      }
      _guardarProgresoInmediato();
    });

    _configurarModoInmersivo();
    _inicializarBrilloYVolumen();
    _inicializarMotorReproduccion();
  }

  /// Configura pantalla completa inmersiva permitiendo orientación natural.
  Future<void> _configurarModoInmersivo() async {
    _sincronizarModoBarrasSistema();
    // Orientación libre al abrir: el reproductor se adapta a cualquier posición
    // en que se sostenga el teléfono (vertical u horizontal) y rota con los sensores.
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitDown,
    ]);
    await WakelockPlus.enable();
  }

  /// Inicializa los niveles de brillo y volumen actuales del dispositivo.
  Future<void> _inicializarBrilloYVolumen() async {
    try {
      _valorBrilloActual = await ScreenBrightness.instance.application;
    } catch (_) {
      _valorBrilloActual = 0.5;
    }
    _opacidadFiltroNoche.value = 0.0;

    try {
      _volumenSistemaActual = (await _controladorVolumen.getVolume()).clamp(
        0.0,
        1.0,
      );
      _controladorVolumen.showSystemUI = false;
      _controladorVolumen.listener((volumen) {
        if (!mounted || _estaSaliendo) return;
        if (_modoGestoActivo != _ModoGestoTactil.volumen) {
          _volumenSistemaActual = volumen.clamp(0.0, 1.0);
          if (!LogicaAmplificadorAudio.estaActivo(_boostAudioActual)) {
            _valorVolumenActual = _volumenSistemaActual;
          }
        }
      });
    } catch (_) {
      _volumenSistemaActual = 0.5;
    }
    _valorVolumenActual = LogicaAmplificadorAudio.estaActivo(_boostAudioActual)
        ? _boostAudioActual
        : _volumenSistemaActual;
  }

  /// Inicializa el motor multimedia basado en libmpv con fallback automático.
  Future<void> _inicializarMotorReproduccion() async {
    try {
      // Reutilizar motor y controlador existentes si venimos de expandir el PiP
      if (widget.reproductorExistente != null &&
          widget.controladorExistente != null) {
        _reproductor = widget.reproductorExistente!;
        _controladorVideo = widget.controladorExistente!;
        _reproductorCreado = true;
        _cadenaModoNocheMontada =
            ServicioPreferencias.modoNocheAudioNotifier.value;
        _intensidadModoNocheActual = _cadenaModoNocheMontada ? 1.0 : 0.0;
        _reanudacionAplicada = true;
        _progresoFinalizadoLimpiado = _videoActual.estaCompletado;
        _velocidadActual = _reproductor.state.rate > 0
            ? _reproductor.state.rate
            : 1.0;
        _boostAudioActual = LogicaAmplificadorAudio.desdeVolumenMpv(
          _reproductor.state.volume,
        );
        _ultimoVolumenMpvAplicado = LogicaAmplificadorAudio.aVolumenMpv(
          _boostAudioActual,
        );
        if (LogicaAmplificadorAudio.estaActivo(_boostAudioActual)) {
          _valorVolumenActual = _boostAudioActual;
        }
        _ultimaPosicionValidaMs = _reproductor.state.position.inMilliseconds > 0
            ? _reproductor.state.position.inMilliseconds
            : _videoActual.posicionGuardadaMs;
        _estabaReproduciendoMotor = _reproductor.state.playing;
        // El motor ya viene reproduciendo desde el mini-reproductor con sus pistas activas:
        // no tocar aid/sid para garantizar cero cortes de audio ni parpadeo de subtítulos.
        _restauracionAudioResuelta = true;
        _restauracionSubtituloResuelta = true;
        final rutaPip = _videoActual.ruta;
        unawaited(
          ServicioPreferencias.obtenerConfiguracionPistasVideo(rutaPip)
              .then((cfg) {
                if (mounted && !_estaSaliendo && _videoActual.ruta == rutaPip) {
                  _configPistasGuardada ??= cfg;
                }
              })
              .catchError((_) {}),
        );

        _configurarSuscripcionesMotor();
        _sincronizarEstadoInterfaz();

        GestorPipGlobal.instancia.registrarSesion(
          video: _videoActual,
          reproductor: _reproductor,
          controladorVideo: _controladorVideo,
          playlist: _playlist,
          indiceActual: _indiceActual,
        );
        GestorPipGlobal.instancia.marcarReproductorCompleto();

        if (mounted) {
          setState(() {
            _estaInicializado = true;
          });
        }
        _controladorVistaPrevia.prepararParaVideo(
          _videoActual.ruta,
          duracionInicialMs: _videoActual.duracionTotalMs,
        );
        unawaited(_cargarCapitulosDesdeMetadatos());
        unawaited(_cargarPistasDesdeMotor());
        _reiniciarTemporizadorOcultarControles();
        return;
      }

      // Esperar cualquier guardado pendiente de la salida previa antes de leer disco.
      if (PantallaReproductor.ultimoGuardadoFuture != null) {
        try {
          await PantallaReproductor.ultimoGuardadoFuture;
        } catch (_) {}
      }
      await ServicioPreferencias.esperarEscriturasPendientes();
      if (!mounted || _estaSaliendo) return;

      // Adquirir instancia precalentada del pool (<50 ms) EN PARALELO con
      // verificación de archivo, posición y pistas guardadas (un solo Future.wait antes de open).
      final archivoInicial = File(_videoActual.ruta);
      final datosInicio = await Future.wait<Object?>([
        PiscinaReproductor.instancia.adquirir(),
        archivoInicial.exists(),
        ServicioPreferencias.esVideoCompletado(_videoActual.ruta),
        ServicioPreferencias.obtenerPosicionGuardada(_videoActual.ruta),
        ServicioPreferencias.obtenerDuracionGuardada(_videoActual.ruta),
        ServicioPreferencias.obtenerConfiguracionPistasVideo(_videoActual.ruta),
      ]);
      if (!mounted || _estaSaliendo) return;

      final instanciaMotor = datosInicio[0] as InstanciaMotorVideo;
      _reproductor = instanciaMotor.reproductor;
      _controladorVideo = instanciaMotor.controlador;
      _cadenaModoNocheMontada =
          ServicioPreferencias.modoNocheAudioNotifier.value;
      _intensidadModoNocheActual = _cadenaModoNocheMontada ? 1.0 : 0.0;

      // Montar de inmediato `_LienzoVideo` para que Android adjunte el Surface
      // en paralelo con `open()` sin esperar a que termine la carga.
      setState(() {
        _reproductorCreado = true;
      });

      await _cargarYReproducirVideo(
        esAperturaInicial: true,
        omitirEsperaEscritura: true,
        datosArchivoPrecargados: datosInicio.sublist(1),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _tieneError = true;
        _mensajeError = 'Error al inicializar el reproductor: $e';
      });
    }
  }

  /// Configura las escuchas reactivas del reproductor multimedia.
  void _configurarSuscripcionesMotor() {
    for (final s in _suscripciones) {
      s.cancel();
    }
    _suscripciones.clear();

    final idCargaSuscripcion = _idCargaVideo;

    // 1. Escuchar posición
    _suscripciones.add(
      _reproductor.stream.position.listen((pos) {
        if (!mounted ||
            _estaSaliendo ||
            _arrastrandoScrubber ||
            _seekEnVuelo ||
            idCargaSuscripcion != _idCargaVideo) {
          return;
        }
        final posMs = pos.inMilliseconds;
        if (_acumuladorSalto.debeIgnorarPosicionMotor(posMs)) {
          return;
        }
        final durMotorMs = _reproductor.state.duration.inMilliseconds;
        final durMs = durMotorMs > 0 ? durMotorMs : _videoActual.duracionTotalMs;

        // Bucle A-B activo
        if (_buclePuntoA != null && _buclePuntoB != null) {
          if (posMs >= _buclePuntoB!) {
            _reproductor.seek(Duration(milliseconds: _buclePuntoA!));
            return;
          }
        }

        // Si aún estamos confirmando la reanudación inicial, detectar si el motor
        // ya aterrizó en el punto objetivo y evitar sobrescribir el progreso con 0.
        if (!_reanudacionAplicada) {
          if (_objetivoReanudacionMs > 0 &&
              LogicaReanudacionVideo.estaReanudacionConfirmada(
                posicionActualMs: posMs,
                objetivoMs: _objetivoReanudacionMs,
              )) {
            _reanudacionAplicada = true;
            _ultimaPosicionValidaMs = posMs;
            _videoActual.posicionGuardadaMs = posMs;
            _videoActual.estaCompletado = false;
            _ultimoGuardadoTimestamp = DateTime.now().millisecondsSinceEpoch;
          } else {
            return;
          }
        }

        if (posMs > 0) {
          _ultimaPosicionValidaMs = posMs;
        }

        final videoCompletado =
            _reproductor.state.completed || _esVideoCompletado(posMs, durMs);
        if (videoCompletado) {
          _videoActual.estaCompletado = true;
          _videoActual.posicionGuardadaMs = 0;
          if (!_progresoFinalizadoLimpiado) {
            _progresoFinalizadoLimpiado = true;
            unawaited(
              ServicioPreferencias.marcarVideoCompletado(
                _videoActual.ruta,
                duracionTotalMs: durMs,
                completado: true,
              ),
            );
          }
        } else {
          // Solo desmarca completado si el usuario rebobina antes del 90% intencionalmente
          if (!_videoActual.estaCompletado ||
              (durMs > 0 &&
                  posMs < durMs * 0.90 &&
                  posMs > 0 &&
                  !_reproductor.state.completed)) {
            final salioDeCompletado =
                _videoActual.estaCompletado || _progresoFinalizadoLimpiado;
            _videoActual.estaCompletado = false;
            if (posMs > 0) {
              _videoActual.posicionGuardadaMs = posMs;
            }
            _progresoFinalizadoLimpiado = false;
            if (salioDeCompletado &&
                _configPistasGuardada != null &&
                _configPistasGuardada!.tienePersonalizacion) {
              unawaited(
                ServicioPreferencias.guardarConfiguracionPistasVideo(
                  _videoActual.ruta,
                  _configPistasGuardada!,
                ).catchError((_) {}),
              );
            }
          }
        }
        if (durMs > 0) {
          _videoActual.duracionTotalMs = durMs;
        }

        if (_mostrarControles) {
          if ((posMs - _ultimaPosicionMs).abs() >= 200 ||
              !_reproductor.state.playing) {
            _ultimaPosicionMs = posMs;
            _actualizarProgreso(
              posicionMs: posMs,
              duracionMs: durMs,
              bufferMs: _reproductor.state.buffer.inMilliseconds,
            );
          }
        }
        _actualizarCapituloSaltar(posMs, durMs);
        _evaluarDisparoAvisoSiguiente(posMs, durMs);

        // Throttling de disco cada 5s
        final ahora = DateTime.now().millisecondsSinceEpoch;
        if (ahora - _ultimoGuardadoTimestamp >= 5000 &&
            _reproductor.state.playing) {
          _ultimoGuardadoTimestamp = ahora;
          if (videoCompletado || _videoActual.estaCompletado) {
            if (!_progresoFinalizadoLimpiado) {
              _progresoFinalizadoLimpiado = true;
              _videoActual.estaCompletado = true;
              _videoActual.posicionGuardadaMs = 0;
              unawaited(
                ServicioPreferencias.marcarVideoCompletado(
                  _videoActual.ruta,
                  duracionTotalMs: durMs,
                  completado: true,
                ),
              );
            }
          } else if (!_videoActual.estaCompletado &&
              posMs > LogicaReanudacionVideo.umbralMinimoProgresoMs) {
            unawaited(
              ServicioPreferencias.guardarProgresoVideo(
                rutaVideo: _videoActual.ruta,
                posicionMs: posMs,
                duracionTotalMs: durMs,
              ),
            );
          }
        }
      }),
    );

    // 2. Escuchar fin de video y estado de reproducción
    _suscripciones.add(
      _reproductor.stream.completed.listen((completado) async {
        if (!mounted ||
            _estaSaliendo ||
            !completado ||
            idCargaSuscripcion != _idCargaVideo) {
          return;
        }
        if (_velocidadRapida2xActiva.value) {
          _alFinalizarPulsacionLarga();
        }
        final durMotorMs = _reproductor.state.duration.inMilliseconds;
        final durMs = durMotorMs > 0 ? durMotorMs : _videoActual.duracionTotalMs;
        _videoActual.estaCompletado = true;
        _videoActual.posicionGuardadaMs = 0;
        _progresoFinalizadoLimpiado = true;
        _configPistasGuardada = null;
        _subtituloExternoGuardadoExiste = false;
        await ServicioPreferencias.marcarVideoCompletado(
          _videoActual.ruta,
          duracionTotalMs: durMs,
          completado: true,
        );
        if (!mounted || _estaSaliendo || idCargaSuscripcion != _idCargaVideo) {
          return;
        }
        if (_apagarAlTerminarVideo) {
          _manejarSalida();
          return;
        }
        if (_indiceActual < _playlist.length - 1) {
          if (_reproduccionAutomatica) {
            _iniciarCuentaRegresivaAutoplay();
          } else {
            _actualizarReproduccion(reproduciendo: false);
          }
        }
      }),
    );

    _suscripciones.add(
      _reproductor.stream.playing.listen((reproduciendo) {
        if (!mounted || _estaSaliendo || idCargaSuscripcion != _idCargaVideo) {
          return;
        }
        _actualizarReproduccion(reproduciendo: reproduciendo);
        // Al pausar (botón, foco de audio, auriculares), persistir de inmediato.
        if (_estabaReproduciendoMotor &&
            !reproduciendo &&
            _estaInicializado &&
            _reanudacionAplicada) {
          unawaited(_guardarProgresoInmediato().catchError((_) {}));
        }
        _estabaReproduciendoMotor = reproduciendo;
      }),
    );

    // 3. Escuchar buffering
    _suscripciones.add(
      _reproductor.stream.buffering.listen((cargando) {
        if (mounted && !_estaSaliendo && idCargaSuscripcion == _idCargaVideo) {
          _actualizarReproduccion(cargando: cargando);
        }
      }),
    );

    // 4. Escuchar duración
    _suscripciones.add(
      _reproductor.stream.duration.listen((dur) {
        if (mounted &&
            dur > Duration.zero &&
            !_estaSaliendo &&
            idCargaSuscripcion == _idCargaVideo) {
          ServicioDuracionVideo.registrarDuracionEnMemoria(
            _videoActual,
            dur.inMilliseconds,
          );
          _actualizarProgreso(duracionMs: dur.inMilliseconds);
          _controladorVistaPrevia.actualizarDuracion(dur.inMilliseconds);
          if (!_capitulosConsultadosTrasDuracion &&
              _capitulosNotifier.value.isEmpty) {
            _capitulosConsultadosTrasDuracion = true;
            unawaited(_cargarCapitulosDesdeMetadatos());
          }
          if (!_pistasConsultadasTrasDuracion) {
            _pistasConsultadasTrasDuracion = true;
            unawaited(_cargarPistasDesdeMotor());
          }
        }
      }),
    );

    // 4.5 Escuchar cambios en la lista de pistas y pista seleccionada
    _suscripciones.add(
      _reproductor.stream.tracks.listen((_) {
        if (mounted && !_estaSaliendo && idCargaSuscripcion == _idCargaVideo) {
          unawaited(_cargarPistasDesdeMotor());
        }
      }),
    );
    _suscripciones.add(
      _reproductor.stream.track.listen((_) {
        if (mounted && !_estaSaliendo && idCargaSuscripcion == _idCargaVideo) {
          unawaited(_cargarPistasDesdeMotor());
        }
      }),
    );

    // 5. Escuchar errores del reproductor con auto-fallback preservando posición
    _suscripciones.add(
      _reproductor.stream.error.listen((error) async {
        if (!mounted || _estaSaliendo || idCargaSuscripcion != _idCargaVideo) {
          return;
        }

        // Errores no fatales de filtros de audio/subtítulos nunca deben tumbar el video:
        // limpiamos el filtro fallido y dejamos la reproducción continuar intacta.
        if (PantallaReproductor.esErrorFiltroNoFatal(error)) {
          _cadenaModoNocheDisponible = false;
          _cadenaModoNocheMontada = false;
          try {
            final dynamic platform = _reproductor.platform;
            if (platform != null) {
              await platform.setProperty('af', '');
            }
          } catch (_) {}
          return;
        }

        final errorLower = error.toLowerCase();

        if (!_reintentadoConSoftware &&
            (errorLower.contains('codec') ||
                errorLower.contains('format') ||
                errorLower.contains('open') ||
                errorLower.contains('exceeds'))) {
          _reintentadoConSoftware = true;
          try {
            final posPreservarMs = _ultimaPosicionValidaMs >
                    LogicaReanudacionVideo.umbralMinimoProgresoMs
                ? _ultimaPosicionValidaMs
                : _objetivoReanudacionMs;
            final dynamic platform = _reproductor.platform;
            if (platform != null) {
              await platform.setProperty('hwdec', 'no');
              await _aplicarPropiedadesPistasPreReapertura(platform);
            }
            final mediaFallback = posPreservarMs >
                    LogicaReanudacionVideo.umbralMinimoProgresoMs
                ? Media(
                    _videoActual.ruta,
                    start: Duration(milliseconds: posPreservarMs),
                  )
                : Media(_videoActual.ruta);
            await _reproductor.open(mediaFallback, play: true);
            unawaited(_cargarPistasDesdeMotor());
            if (posPreservarMs >
                    LogicaReanudacionVideo.umbralMinimoProgresoMs &&
                mounted &&
                !_estaSaliendo &&
                idCargaSuscripcion == _idCargaVideo) {
              _reanudacionAplicada = false;
              _objetivoReanudacionMs = posPreservarMs;
              unawaited(
                _verificarReanudacion(posPreservarMs, idCargaSuscripcion),
              );
            }
            return;
          } catch (_) {}
        }

        setState(() {
          _tieneError = true;
          _mensajeError = error;
        });
      }),
    );
  }

  Future<void> _cargarYReproducirVideo({
    bool esAperturaInicial = false,
    bool omitirEsperaEscritura = false,
    List<Object?>? datosArchivoPrecargados,
  }) async {
    final idCarga = ++_idCargaVideo;
    _reanudacionAplicada = false;
    _progresoFinalizadoLimpiado = false;
    _objetivoReanudacionMs = 0;
    _ultimaPosicionValidaMs = 0;
    _usuarioHizoSeekManual = false;
    _estabaReproduciendoMotor = false;
    _cancelarSaltoPendienteYReiniciar();
    _ultimoDetalleDobleToque = null;
    _seekEnVuelo = false;
    _seekPendienteMs = null;
    _seekPendienteExacto = false;
    _temporizadorGuardarSeek?.cancel();
    _configPistasGuardada = null;
    _subtituloExternoGuardadoExiste = false;
    _restauracionAudioResuelta = false;
    _restauracionSubtituloResuelta = false;
    _reconciliandoPistas = false;
    _ultimaSubVisibilityAplicada = null;
    _rutasSubtitulosExternosCargados.clear();

    try {
      if (!omitirEsperaEscritura) {
        if (PantallaReproductor.ultimoGuardadoFuture != null) {
          try {
            await PantallaReproductor.ultimoGuardadoFuture;
          } catch (_) {}
        }
        await ServicioPreferencias.esperarEscriturasPendientes();
        if (!mounted || _estaSaliendo || idCarga != _idCargaVideo) return;
      }

      // Leer existencia y estado persistido en un único lote paralelo (o usar el ya precargado).
      final List<Object?> datosArchivo;
      if (datosArchivoPrecargados != null &&
          datosArchivoPrecargados.length >= 5) {
        datosArchivo = datosArchivoPrecargados;
      } else {
        final archivo = File(_videoActual.ruta);
        datosArchivo = await Future.wait<Object?>([
          archivo.exists(),
          ServicioPreferencias.esVideoCompletado(_videoActual.ruta),
          ServicioPreferencias.obtenerPosicionGuardada(_videoActual.ruta),
          ServicioPreferencias.obtenerDuracionGuardada(_videoActual.ruta),
          ServicioPreferencias.obtenerConfiguracionPistasVideo(
            _videoActual.ruta,
          ),
        ]);
        if (!mounted || _estaSaliendo || idCarga != _idCargaVideo) return;
      }

      final existeArchivo = datosArchivo[0] as bool;
      if (!existeArchivo) {
        setState(() {
          _tieneError = true;
          _mensajeError = 'El archivo de video no existe o no se puede leer.';
        });
        return;
      }

      final estaCompletadoEnDisco = datosArchivo[1] as bool;
      final posicionDiscoMs = estaCompletadoEnDisco
          ? 0
          : (datosArchivo[2] as int);
      final duracionDiscoMs = datosArchivo[3] as int;
      final configPistas = datosArchivo[4] as ConfiguracionPistasVideo?;

      var subtituloExternoExiste = false;
      final rutaSubExterno = configPistas?.subtituloRutaExterna?.trim();
      if (configPistas != null &&
          configPistas.subtituloEsExterno &&
          rutaSubExterno != null &&
          rutaSubExterno.isNotEmpty) {
        try {
          subtituloExternoExiste = await File(rutaSubExterno).exists();
        } catch (_) {
          subtituloExternoExiste = false;
        }
        if (!mounted || _estaSaliendo || idCarga != _idCargaVideo) return;
      }
      _configPistasGuardada = configPistas;
      _subtituloExternoGuardadoExiste = subtituloExternoExiste;

      _videoActual.estaCompletado = estaCompletadoEnDisco;
      if (duracionDiscoMs > 0 && _videoActual.duracionTotalMs <= 0) {
        _videoActual.duracionTotalMs = duracionDiscoMs;
      }
      final duracionConocidaMs = duracionDiscoMs > 0
          ? duracionDiscoMs
          : _videoActual.duracionTotalMs;

      final objetivoInicialMs =
          LogicaReanudacionVideo.calcularObjetivoReanudacionMs(
            posicionDiscoMs: posicionDiscoMs,
            posicionMemoriaMs: _videoActual.posicionGuardadaMs,
            completadoEnDisco: estaCompletadoEnDisco,
            duracionConocidaMs: duracionConocidaMs,
          );
      _objetivoReanudacionMs = objetivoInicialMs;

      if (objetivoInicialMs > 0) {
        _videoActual.posicionGuardadaMs = objetivoInicialMs;
        _actualizarProgreso(
          posicionMs: objetivoInicialMs,
          duracionMs: duracionConocidaMs,
        );
      }

      // Configurar suscripciones reactivas del motor antes de abrir
      _configurarSuscripcionesMotor();

      // Montar/desmontar `af` ANTES de `open()` solo cuando cambió el estado real
      // de Modo Noche (evita round-trips IPC y filtros FFmpeg innecesarios si está apagado).
      final modoNocheInicial = ServicioPreferencias.modoNocheAudioNotifier.value;
      final intensidadInicial = modoNocheInicial ? 1.0 : 0.0;
      final dynamic platformPreOpen = _reproductor.platform;
      final tareasPreOpen = <Future<void>>[];
      if (platformPreOpen != null && _cadenaModoNocheDisponible) {
        if (_cadenaModoNocheMontada != modoNocheInicial) {
          tareasPreOpen.add(
            _establecerPropiedadMpvSegura(
              platformPreOpen,
              'af',
              modoNocheInicial
                  ? LogicaModoNocheAudio.construirCadenaAf(intensidad: 1.0)
                  : '',
            ),
          );
          _cadenaModoNocheMontada = modoNocheInicial;
        }
        _intensidadModoNocheActual = intensidadInicial;
      }

      // Fijar `aid`, `sid` y `sub-visibility` ANTES de `open()` para que libmpv
      // abra directamente las pistas guardadas en caché desde el fotograma 0 y
      // durante el seek `Media.start` (cero cortes de audio y cero trabado de subtítulos).
      final propsPistasPreOpen =
          LogicaPersistenciaPistas.calcularPropiedadesPreApertura(
            config: configPistas,
            esAperturaInicial: esAperturaInicial,
            subtituloExternoExiste: subtituloExternoExiste,
          );
      if (platformPreOpen != null && propsPistasPreOpen.isNotEmpty) {
        for (final entrada in propsPistasPreOpen.entries) {
          tareasPreOpen.add(
            _establecerPropiedadMpvSegura(
              platformPreOpen,
              entrada.key,
              entrada.value,
            ),
          );
        }
        if (propsPistasPreOpen.containsKey('sub-visibility')) {
          _ultimaSubVisibilityAplicada = propsPistasPreOpen['sub-visibility'];
        }
      } else if (esAperturaInicial) {
        _ultimaSubVisibilityAplicada = 'no';
      }
      if (tareasPreOpen.isNotEmpty) {
        await Future.wait<void>(tareasPreOpen);
      }

      // Abrir directo con `play: true` y `Media.start` nativo de libmpv (hook on_load)
      // para arrancar reproducción en el primer frame sin bloquear esperando `duration`.
      final media = objetivoInicialMs > 0
          ? Media(
              _videoActual.ruta,
              start: Duration(milliseconds: objetivoInicialMs),
            )
          : Media(_videoActual.ruta);

      // Evita que el primer evento del motor escriba 0 sobre el progreso guardado.
      _ultimoGuardadoTimestamp = DateTime.now().millisecondsSinceEpoch;
      _reanudacionAplicada = objetivoInicialMs == 0;

      await _reproductor.open(media, play: true);
      if (!mounted || _estaSaliendo || idCarga != _idCargaVideo) return;

      _sincronizarEstadoInterfaz();

      // Registrar sesión en GestorPipGlobal para persistencia en miniplayer
      GestorPipGlobal.instancia.registrarSesion(
        video: _videoActual,
        reproductor: _reproductor,
        controladorVideo: _controladorVideo,
        playlist: _playlist,
        indiceActual: _indiceActual,
      );

      setState(() {
        _estaInicializado = true;
      });

      // Aplicar propiedades secundarias (velocidad, retardos, estilo de subtítulos,
      // modo noche) en paralelo sin retrasar jamás el primer fotograma.
      unawaited(_aplicarPropiedadesSecundariasPostApertura(idCarga));

      _controladorVistaPrevia.prepararParaVideo(
        _videoActual.ruta,
        duracionInicialMs: _videoActual.duracionTotalMs,
      );

      unawaited(_cargarCapitulosDesdeMetadatos());
      unawaited(_cargarPistasDesdeMotor());
      _programarReintentosDeteccionPistas(idCarga);
      unawaited(_buscarYCargarSubtitulosLocales(idCarga));

      if (objetivoInicialMs > 0) {
        unawaited(_verificarReanudacion(objetivoInicialMs, idCarga));
      }
      _reiniciarTemporizadorOcultarControles();
    } catch (e) {
      if (!mounted || idCarga != _idCargaVideo) return;
      setState(() {
        _tieneError = true;
        _mensajeError = 'Error al decodificar el video: $e';
      });
    }
  }

  /// Aplica velocidad, retardos y estilo de subtítulos en paralelo tras
  /// despachar `open(play: true)` para mantener la apertura instantánea.
  Future<void> _aplicarPropiedadesSecundariasPostApertura(int idCarga) async {
    if (!mounted || _estaSaliendo || !_reproductorCreado || idCarga != _idCargaVideo) {
      return;
    }
    try {
      final prefs = await Future.wait<double>([
        ServicioPreferencias.obtenerVelocidadPreferida(),
        ServicioPreferencias.obtenerDesfaseSubtitulos(),
        ServicioPreferencias.obtenerDesfaseAudio(),
      ]);
      if (!mounted || _estaSaliendo || !_reproductorCreado || idCarga != _idCargaVideo) {
        return;
      }
      _velocidadActual = prefs[0];
      _desfaseSubtitulosSegundos = prefs[1];
      _desfaseAudioSegundos = prefs[2];

      final dynamic platform = _reproductor.platform;
      final tareas = <Future<void>>[];

      if ((_velocidadActual - 1.0).abs() > 0.001) {
        tareas.add(_reproductor.setRate(_velocidadActual).catchError((_) {}));
      }
      if (platform != null) {
        if (_desfaseSubtitulosSegundos != 0.0) {
          tareas.add(
            _establecerPropiedadMpvSegura(
              platform,
              'sub-delay',
              _desfaseSubtitulosSegundos.toStringAsFixed(3),
            ),
          );
        }
        if (_desfaseAudioSegundos != 0.0) {
          tareas.add(
            _establecerPropiedadMpvSegura(
              platform,
              'audio-delay',
              _desfaseAudioSegundos.toStringAsFixed(3),
            ),
          );
        }
      }
      tareas.add(_aplicarEstiloSubtitulosAlMotor());
      if (tareas.isNotEmpty) {
        await Future.wait<void>(tareas);
      }
    } catch (_) {}
  }

  /// Verifica en varios intentos tras iniciar la reproducción que el motor haya
  /// aterrizado en el punto guardado (cubre decodificadores hardware lentos o
  /// contenedores MKV/MP4 que ignoran el primer seek antes de adjuntar el Surface).
  Future<void> _verificarReanudacion(int objetivoMs, int idCarga) async {
    const intervalosMs = [150, 200, 250, 350, 450, 550, 700];
    var objetivoActual = objetivoMs;

    for (var i = 0; i < intervalosMs.length; i++) {
      await Future<void>.delayed(Duration(milliseconds: intervalosMs[i]));
      if (!mounted ||
          _estaSaliendo ||
          !_reproductorCreado ||
          idCarga != _idCargaVideo ||
          _usuarioHizoSeekManual ||
          _reanudacionAplicada) {
        return;
      }

      final durMs = _reproductor.state.duration.inMilliseconds;
      if (durMs > 0) {
        objetivoActual = LogicaReanudacionVideo.ajustarObjetivoADuracionReal(
          objetivoMs: objetivoMs,
          duracionRealMs: durMs,
        );
        if (objetivoActual <= LogicaReanudacionVideo.umbralMinimoProgresoMs) {
          _objetivoReanudacionMs = 0;
          _reanudacionAplicada = true;
          if (_reproductor.state.position.inMilliseconds >
              LogicaReanudacionVideo.umbralMinimoProgresoMs) {
            try {
              await _reproductor.seek(Duration.zero);
            } catch (_) {}
          }
          return;
        }
      }

      final posicionActualMs = _reproductor.state.position.inMilliseconds;
      if (LogicaReanudacionVideo.estaReanudacionConfirmada(
        posicionActualMs: posicionActualMs,
        objetivoMs: objetivoActual,
      )) {
        _reanudacionAplicada = true;
        _ultimaPosicionValidaMs = posicionActualMs;
        _videoActual.posicionGuardadaMs = posicionActualMs;
        _videoActual.estaCompletado = false;
        _ultimoGuardadoTimestamp = DateTime.now().millisecondsSinceEpoch;
        _sincronizarEstadoInterfaz();
        return;
      }

      // Reintentar seek cuando la duración ya está lista o tras el primer intento
      if (durMs > 0 || i >= 1) {
        try {
          await _reproductor.seek(Duration(milliseconds: objetivoActual));
        } catch (_) {}
      }
    }

    if (!mounted ||
        _estaSaliendo ||
        idCarga != _idCargaVideo ||
        _usuarioHizoSeekManual) {
      return;
    }

    final posicionFinalMs = _reproductor.state.position.inMilliseconds;
    _reanudacionAplicada = true;
    if (LogicaReanudacionVideo.estaReanudacionConfirmada(
      posicionActualMs: posicionFinalMs,
      objetivoMs: objetivoActual,
    )) {
      _ultimaPosicionValidaMs = posicionFinalMs;
      _videoActual.posicionGuardadaMs = posicionFinalMs;
    } else {
      _ultimaPosicionValidaMs = objetivoActual;
      _videoActual.posicionGuardadaMs = objetivoActual;
    }
    _ultimoGuardadoTimestamp = DateTime.now().millisecondsSinceEpoch;
    _sincronizarEstadoInterfaz();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _temporizadorPausaSegundoPlano?.cancel();
        _temporizadorPausaSegundoPlano = null;
        break;

      case AppLifecycleState.inactive:
        // IMPORTANTE: Al bajar la barra de notificaciones, abrir ajustes rápidos,
        // panel de volumen o cambiar de app (Recents), Android emite 'inactive'.
        // NUNCA pausar el video aquí, pero sí respaldar el progreso inmediatamente
        // para no perderlo si el sistema mata o cambia de app de golpe.
        unawaited(_guardarProgresoInmediato().catchError((_) {}));
        break;

      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _alFinalizarPulsacionLarga();
        unawaited(_guardarProgresoInmediato().catchError((_) {}));
        // Si no está en PiP, dar una ventana de gracia para permitir la transición a PiP del sistema.
        // Si tras la ventana de gracia sigue en segundo plano y NO está en PiP (ej: pantalla bloqueada),
        // pausar para ahorrar batería y detener el audio.
        _temporizadorPausaSegundoPlano?.cancel();
        if (!ServicioPipNativo.estaEnPip) {
          _temporizadorPausaSegundoPlano =
              Timer(const Duration(milliseconds: 700), () {
            if (!mounted) return;
            if (!ServicioPipNativo.estaEnPip &&
                _estaInicializado &&
                _reproductor.state.playing) {
              unawaited(_guardarProgresoInmediato().catchError((_) {}));
              _reproductor.pause();
            }
          });
        }
        break;

      case AppLifecycleState.detached:
        unawaited(_guardarProgresoInmediato().catchError((_) {}));
        break;
    }
  }

  bool _esVideoCompletado(int posicionMs, int duracionMs) {
    return LogicaReanudacionVideo.esVideoCompletado(
      posicionMs: posicionMs,
      duracionMs: duracionMs,
    );
  }

  Future<void> _guardarProgresoInmediato({int? posicionForzadaMs}) {
    if (!_estaInicializado || !_reproductorCreado) {
      return Future<void>.value();
    }
    if (!_reanudacionAplicada && posicionForzadaMs == null) {
      // Proteger contra sobreescribir con 0 mientras aún no ha aterrizado la reanudación.
      return Future<void>.value();
    }

    // Capturar toda la lectura de estado de forma SINCRÓNICA antes de cualquier await.
    final ruta = _videoActual.ruta;
    final posMs = LogicaReanudacionVideo.resolverPosicionParaGuardar(
      posicionMotorMs: _reproductor.state.position.inMilliseconds,
      ultimaPosicionValidaMs: _ultimaPosicionValidaMs,
      posicionForzadaMs: posicionForzadaMs,
    );
    final durMotorMs = _reproductor.state.duration.inMilliseconds;
    final durMs = durMotorMs > 0 ? durMotorMs : _videoActual.duracionTotalMs;
    final esCompletado = posicionForzadaMs == null &&
        (_videoActual.estaCompletado ||
            _reproductor.state.completed ||
            _esVideoCompletado(posMs, durMs));

    if (esCompletado) {
      _videoActual.posicionGuardadaMs = 0;
      _videoActual.estaCompletado = true;
      if (durMs > 0) _videoActual.duracionTotalMs = durMs;
      _progresoFinalizadoLimpiado = true;
      return ServicioPreferencias.marcarVideoCompletado(
        ruta,
        duracionTotalMs: durMs,
        completado: true,
      );
    }

    if (posMs > LogicaReanudacionVideo.umbralMinimoProgresoMs) {
      _ultimaPosicionValidaMs = posMs;
      _videoActual.posicionGuardadaMs = posMs;
      if (durMs > 0) _videoActual.duracionTotalMs = durMs;
      _videoActual.estaCompletado = false;
      _progresoFinalizadoLimpiado = false;
      return ServicioPreferencias.guardarProgresoVideo(
        rutaVideo: ruta,
        posicionMs: posMs,
        duracionTotalMs: durMs,
      );
    }

    if (durMs > 0) {
      _videoActual.duracionTotalMs = durMs;
      return ServicioPreferencias.guardarDuracionVideo(ruta, durMs);
    }

    return Future<void>.value();
  }

  /// Regresa inmediatamente y deja que la biblioteca absorba la rotación.
  void _manejarSalida() {
    if (_estaSaliendo) return;
    _cancelarSaltoPendienteYReiniciar();
    _estaSaliendo = true;
    _idCargaVideo++;
    _cancelarCuentaRegresivaAutoplay();
    _controladorVistaPrevia.liberarRecursos();

    // IMPORTANTE: Capturar y persistir la posición ANTES de limpiar la sesión PiP
    // o disponer el reproductor, evitando leer posición 0 de un motor ya liberado.
    if (_estaInicializado) {
      PantallaReproductor.ultimoGuardadoFuture = _guardarProgresoInmediato();
    }

    // Limpiar la sesión global de PiP SIN disponer el motor (lo liberará dispose()).
    unawaited(
      GestorPipGlobal.instancia.cerrar(
        guardarProgreso: false,
        disponerReproductor: false,
      ),
    );

    try {
      unawaited(ScreenBrightness.instance.resetApplicationScreenBrightness());
    } catch (_) {}
    unawaited(WakelockPlus.disable());
    unawaited(
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    );
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.edgeToEdge,
        overlays: SystemUiOverlay.values,
      ),
    );

    // Cerrar en este mismo frame. `abrir` restaurará barras y orientación
    // después de que la biblioteca vuelva a estar completamente visible.
    Navigator.of(context).pop();
  }

  /// Minimiza el reproductor al mini-reproductor in-app manteniendo la reproducción continua sin cortes.
  void _minimizarAPip() {
    if (_estaSaliendo) return;
    if (!_estaInicializado || _tieneError) {
      _manejarSalida();
      return;
    }

    _forzarDespachoSaltoPendiente();
    _finalizarRafagaSalto();
    _estaSaliendo = true;
    _idCargaVideo++;
    _cancelarCuentaRegresivaAutoplay();
    _controladorVistaPrevia.liberarRecursos();
    PantallaReproductor.ultimoGuardadoFuture = _guardarProgresoInmediato();

    try {
      unawaited(ScreenBrightness.instance.resetApplicationScreenBrightness());
    } catch (_) {}
    unawaited(WakelockPlus.disable());
    unawaited(
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    );
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.edgeToEdge,
        overlays: SystemUiOverlay.values,
      ),
    );

    // Registrar y ceder el reproductor al gestor global sin destruirlo
    GestorPipGlobal.instancia.registrarSesion(
      video: _videoActual,
      reproductor: _reproductor,
      controladorVideo: _controladorVideo,
      playlist: _playlist,
      indiceActual: _indiceActual,
    );
    GestorPipGlobal.instancia.minimizar();
    _reproductorCedidoAlPip = true;

    Navigator.of(context).pop();
  }

  void _actualizarProgreso({int? posicionMs, int? duracionMs, int? bufferMs}) {
    if (!mounted || _estaSaliendo) return;
    final siguienteEstado = _estadoProgreso.value.copiarCon(
      posicionMs: posicionMs,
      duracionMs: duracionMs,
      bufferMs: bufferMs,
    );
    _estadoProgreso.value = siguienteEstado;
    _evaluarDisparoAvisoSiguiente(
      siguienteEstado.posicionMs,
      siguienteEstado.duracionMs,
    );
  }

  void _evaluarDisparoAvisoSiguiente(int posicionMs, int duracionMs) {
    if (!_estaInicializado ||
        _pantallaBloqueada ||
        _mostrandoCuentaRegresivaAutoplay ||
        ServicioPipNativo.estaEnPip ||
        _indiceActual >= _playlist.length - 1) {
      if (_mostrarAvisoSiguienteNotifier.value) {
        _mostrarAvisoSiguienteNotifier.value = false;
      }
      return;
    }

    if (_mostrarAvisoSiguienteNotifier.value) {
      if (duracionMs > 0 && (duracionMs - posicionMs) <= 6000) {
        _mostrarAvisoSiguienteNotifier.value = false;
      }
      return;
    }

    if (_avisoSiguienteMostradoParaRuta == _videoActual.ruta) return;

    final config = ServicioPreferencias.configAvisoSiguienteNotifier.value;
    if (!config.activo || duracionMs <= 15000 || posicionMs < 2000) return;

    final restanteMs = duracionMs - posicionMs;
    if (restanteMs <= 6000) return;

    final umbralEfectivoMs = math.min(
      config.segundosAntesDelFinal * 1000,
      (duracionMs * 0.35).round(),
    );

    final debeDispararAhora = ConfigAvisoSiguienteVideo.debeDispararAviso(
      posicionMs: posicionMs,
      duracionMs: duracionMs,
      config: config,
    );

    if (debeDispararAhora) {
      _avisoSiguienteMostradoParaRuta = _videoActual.ruta;
      _mostrarAvisoSiguienteNotifier.value = true;
      return;
    }

    // Pre-cargar frames en segundo plano 20 s antes del aviso para que no haya
    // ninguna decodificación VPU/MediaCodec mientras la tarjeta está en pantalla.
    if (!_precargandoFramesAviso &&
        _avisoSiguientePrecargadoParaRuta != _videoActual.ruta &&
        restanteMs <= umbralEfectivoMs + 20000) {
      unawaited(
        _precargarFramesAvisoSiguiente(_playlist[_indiceActual + 1], config),
      );
    }
  }

  Future<void> _precargarFramesAvisoSiguiente(
    ModeloVideo siguienteVideo,
    ConfigAvisoSiguienteVideo config,
  ) async {
    final rutaVideoActual = _videoActual.ruta;
    _precargandoFramesAviso = true;
    _avisoSiguientePrecargadoParaRuta = rutaVideoActual;
    _framesPrecargadosAvisoSiguiente = null;

    try {
      final timestamps = ConfigAvisoSiguienteVideo.generarTimestampsAleatorios(
        duracionMs: siguienteVideo.duracionTotalMs,
        cantidad: config.cantidadFrames,
      );
      final lote = await ServicioMiniaturasVideo.extraerFramesLoteParaAviso(
        siguienteVideo.ruta,
        tiemposMs: timestamps,
        anchoMax: 220,
        calidad: 65,
        pausaEntreFramesMs: 120,
      );
      if (!mounted ||
          _estaSaliendo ||
          _videoActual.ruta != rutaVideoActual ||
          lote.isEmpty) {
        return;
      }
      _framesPrecargadosAvisoSiguiente = lote;
    } finally {
      _precargandoFramesAviso = false;
    }
  }

  void _limpiarEstadoAvisoSiguiente() {
    _mostrarAvisoSiguienteNotifier.value = false;
    _avisoSiguienteMostradoParaRuta = null;
    _avisoSiguientePrecargadoParaRuta = null;
    _framesPrecargadosAvisoSiguiente = null;
    _precargandoFramesAviso = false;
    unawaited(ServicioMiniaturasVideo.cancelarExtraccionFramesAviso());
  }

  void _actualizarReproduccion({bool? reproduciendo, bool? cargando}) {
    if (!mounted || _estaSaliendo) return;
    _estadoReproduccion.value = _estadoReproduccion.value.copiarCon(
      reproduciendo: reproduciendo,
      cargando: cargando,
    );
  }

  void _sincronizarEstadoInterfaz() {
    if (!_reproductorCreado) return;
    _actualizarReproduccion(
      reproduciendo: _reproductor.state.playing,
      cargando: _reproductor.state.buffering,
    );
    final posicionEfectivaMs =
        _acumuladorSalto.obtenerPosicionOptimistaActiva() ??
        _reproductor.state.position.inMilliseconds;
    _actualizarProgreso(
      posicionMs: posicionEfectivaMs,
      duracionMs: _reproductor.state.duration.inMilliseconds,
      bufferMs: _reproductor.state.buffer.inMilliseconds,
    );
  }

  void _notificarCambioOSD() {
    if (!mounted || _estaSaliendo) return;
    _versionOSD.value++;
  }

  /// Alterna play y pause.
  void _alternarPlayPause() {
    if (!_estaInicializado || _estaSaliendo) return;
    _forzarDespachoSaltoPendiente();
    _finalizarRafagaSalto();
    final estabaReproduciendo = _reproductor.state.playing;
    final estabaCompletado = _reproductor.state.completed;

    if (estabaCompletado) {
      // Reabrir sin `start` para que repetir un video completado inicie siempre desde 00:00.
      _usuarioHizoSeekManual = true;
      _reanudacionAplicada = true;
      _objetivoReanudacionMs = 0;
      _ultimaPosicionValidaMs = 0;
      _progresoFinalizadoLimpiado = false;
      _videoActual.estaCompletado = false;
      _videoActual.posicionGuardadaMs = 0;
      _configPistasGuardada = null;
      _subtituloExternoGuardadoExiste = false;
      unawaited(
        () async {
          try {
            final dynamic platform = _reproductor.platform;
            if (platform != null) {
              await _aplicarPropiedadesPistasPreReapertura(platform);
            }
            await _reproductor.open(Media(_videoActual.ruta), play: true);
            if (mounted && !_estaSaliendo) {
              unawaited(_cargarPistasDesdeMotor());
              _programarReintentosDeteccionPistas(_idCargaVideo);
            }
          } catch (_) {}
        }(),
      );
      _reiniciarTemporizadorOcultarControles();
      return;
    }

    // Respuesta visual y háptica en el frame 0 sin esperar ida/vuelta a libmpv
    unawaited(HapticFeedback.selectionClick());
    _actualizarReproduccion(reproduciendo: !estabaReproduciendo);
    if (estabaReproduciendo) {
      unawaited(_guardarProgresoInmediato().catchError((_) {}));
    }
    unawaited(_reproductor.playOrPause().catchError((_) {}));
    _reiniciarTemporizadorOcultarControles();
  }

  void _registrarSeekManualYGuardar(int destinoMs) {
    _usuarioHizoSeekManual = true;
    _reanudacionAplicada = true;
    _ultimaPosicionValidaMs = destinoMs;
    _ultimoGuardadoTimestamp = DateTime.now().millisecondsSinceEpoch;
    if (destinoMs > LogicaReanudacionVideo.umbralMinimoProgresoMs) {
      unawaited(
        _guardarProgresoInmediato(posicionForzadaMs: destinoMs)
            .catchError((_) {}),
      );
    }
  }

  void _programarGuardadoTrasSeek(int destinoMs) {
    _usuarioHizoSeekManual = true;
    _reanudacionAplicada = true;
    _ultimaPosicionValidaMs = destinoMs;
    _ultimoGuardadoTimestamp = DateTime.now().millisecondsSinceEpoch;
    _temporizadorGuardarSeek?.cancel();
    if (destinoMs <= LogicaReanudacionVideo.umbralMinimoProgresoMs) return;
    _temporizadorGuardarSeek = Timer(const Duration(milliseconds: 450), () {
      if (!mounted || _estaSaliendo) return;
      unawaited(
        _guardarProgresoInmediato(posicionForzadaMs: destinoMs)
            .catchError((_) {}),
      );
    });
  }

  /// Ejecuta un seek nativo exacto (`hr-seek=yes` en saltos ±10 s y al soltar
  /// barra/arrastre) o rápido por keyframes (`absolute+keyframes` solo durante
  /// arrastre continuo), usando cola single-flight para no saturar
  /// `libmpv`/`MediaCodec`.
  void _despacharSeek(
    int destinoMs, {
    bool exacto = true,
    bool confirmarSalto = false,
  }) {
    if (!_estaInicializado || _estaSaliendo) return;

    if (exacto || confirmarSalto) {
      _acumuladorSalto.marcarSeekDespachado(destinoMs);
    }

    if (_seekEnVuelo) {
      _seekPendienteMs = destinoMs;
      _seekPendienteExacto = exacto || _seekPendienteExacto;
      return;
    }

    _seekEnVuelo = true;
    final idCargaActual = _idCargaVideo;
    unawaited(_ejecutarSeekNativo(destinoMs, exacto: exacto).whenComplete(() {
      if (_estaSaliendo || !mounted || idCargaActual != _idCargaVideo) {
        _seekEnVuelo = false;
        _seekPendienteMs = null;
        _seekPendienteExacto = false;
        return;
      }

      final siguienteMs = _seekPendienteMs;
      final siguienteExacto = _seekPendienteExacto;
      _seekPendienteMs = null;
      _seekPendienteExacto = false;
      _seekEnVuelo = false;

      if (siguienteMs != null) {
        _despacharSeek(
          siguienteMs,
          exacto: siguienteExacto,
          confirmarSalto: confirmarSalto,
        );
      }
    }));
  }

  Future<void> _ejecutarSeekNativo(int destinoMs, {bool exacto = true}) async {
    try {
      if (!exacto) {
        final dynamic platform = _reproductor.platform;
        if (platform != null) {
          final segundos = (destinoMs / 1000.0).toStringAsFixed(4);
          await platform.command(<String>[
            'seek',
            segundos,
            'absolute+keyframes',
          ]);
          return;
        }
      }
      // Con `hr-seek=yes` en el motor, `_reproductor.seek()` aterriza en el
      // segundo exacto sin rebotar al keyframe anterior y sincroniza `completed`.
      await _reproductor.seek(Duration(milliseconds: destinoMs));
    } catch (_) {}
  }

  /// Despacha de inmediato cualquier salto rápido acumulado que aún espere el
  /// vencimiento del debounce (ej. al pausar, bloquear o minimizar a PiP).
  void _forzarDespachoSaltoPendiente() {
    _temporizadorDespachoSalto?.cancel();
    _temporizadorDespachoSalto = null;
    final pendienteMs = _saltoPendienteDespachoMs;
    _saltoPendienteDespachoMs = null;
    if (pendienteMs != null && _estaInicializado && !_estaSaliendo) {
      _despacharSeek(pendienteMs, exacto: true, confirmarSalto: true);
    }
  }

  /// Finaliza el modo de ráfaga táctil en pantalla (vuelve al doble toque normal).
  void _finalizarRafagaSalto() {
    _temporizadorFinRafagaSalto?.cancel();
    _temporizadorFinRafagaSalto = null;
    if (_enRafagaSaltoNotifier.value) {
      _enRafagaSaltoNotifier.value = false;
    }
  }

  /// Cancela cualquier salto pendiente y limpia el acumulador de ráfagas.
  void _cancelarSaltoPendienteYReiniciar() {
    _temporizadorDespachoSalto?.cancel();
    _temporizadorDespachoSalto = null;
    _saltoPendienteDespachoMs = null;
    _finalizarRafagaSalto();
    _acumuladorSalto.reiniciar();
  }

  /// Ejecuta un salto relativo acumulativo (+10s / -10s) con feedback en el frame 0
  /// y despacho coalescido exacto para evitar colisiones en `MediaCodec`.
  void _ejecutarSaltoRelativo(
    int deltaSegundos, {
    bool activarRafagaPantalla = false,
  }) {
    if (!_estaInicializado || _estaSaliendo) return;
    final durMotorMs = _reproductor.state.duration.inMilliseconds;
    final durMs = durMotorMs > 0 ? durMotorMs : _videoActual.duracionTotalMs;
    final posCrudaMotorMs = _reproductor.state.position.inMilliseconds;
    final posMotorMs = _reproductor.state.completed &&
            posCrudaMotorMs <= 0 &&
            durMs > 0
        ? durMs
        : posCrudaMotorMs;

    final resultado = _acumuladorSalto.registrarSalto(
      deltaSegundos: deltaSegundos,
      posicionActualMotorMs: posMotorMs,
      duracionTotalMs: durMs,
    );

    // 1. Respuesta inmediata en el frame 0: scrubber, OSD y háptica antes de esperar a libmpv
    unawaited(HapticFeedback.selectionClick());
    _actualizarProgreso(posicionMs: resultado.destinoMs);
    _mostrarOSDSeek(resultado.deltaAcumuladoSegundos, resultado.destinoMs);
    _reiniciarTemporizadorOcultarControles();

    // 2. Si el salto nació de un doble toque en pantalla, permitir toques
    //    consecutivos instantáneos (0 ms) estilo YouTube durante la ventana activa.
    if (activarRafagaPantalla) {
      if (!_enRafagaSaltoNotifier.value) {
        _enRafagaSaltoNotifier.value = true;
      }
      _temporizadorFinRafagaSalto?.cancel();
      _temporizadorFinRafagaSalto = Timer(
        _acumuladorSalto.ventanaAcumulacion,
        () {
          if (mounted && !_estaSaliendo) {
            _finalizarRafagaSalto();
          }
        },
      );
    }

    // 3. Despacho inmediato (0 ms) en el primer toque; solo coalescer toques
    //    consecutivos de ráfaga (80 ms) o cuando ya hay un seek en vuelo para
    //    evitar colisiones en MediaCodec sin añadir latencia al salto normal.
    final esToqueConsecutivoRafaga =
        resultado.deltaAcumuladoSegundos.abs() > deltaSegundos.abs();
    _temporizadorDespachoSalto?.cancel();
    _temporizadorDespachoSalto = null;

    if (!esToqueConsecutivoRafaga && !_seekEnVuelo) {
      _saltoPendienteDespachoMs = null;
      _despacharSeek(resultado.destinoMs, exacto: true, confirmarSalto: true);
    } else {
      _saltoPendienteDespachoMs = resultado.destinoMs;
      _temporizadorDespachoSalto = Timer(_debounceRafagaSalto, () {
        if (!mounted || _estaSaliendo) return;
        final destinoFinalMs = _saltoPendienteDespachoMs;
        _saltoPendienteDespachoMs = null;
        if (destinoFinalMs != null) {
          _despacharSeek(
            destinoFinalMs,
            exacto: true,
            confirmarSalto: true,
          );
        }
      });
    }
    _programarGuardadoTrasSeek(resultado.destinoMs);
  }

  /// Salto rápido acumulativo de +10 segundos con respuesta instantánea.
  void _saltarAdelante() => _ejecutarSaltoRelativo(10);

  /// Salto rápido acumulativo de -10 segundos con respuesta instantánea.
  void _saltarAtras() => _ejecutarSaltoRelativo(-10);

  /// Ejecuta una búsqueda rápida no bloqueante por fotogramas clave (Keyframes)
  /// durante arrastre horizontal sin saturar el canal C++ / libmpv.
  void _ejecutarFastSeek(Duration posicion) {
    if (!_estaInicializado || _estaSaliendo) return;
    final ahora = DateTime.now();
    if (ahora.difference(_ultimoFastSeekTimestamp).inMilliseconds >= 45) {
      _ultimoFastSeekTimestamp = ahora;
      _despacharSeek(posicion.inMilliseconds, exacto: false);
    }
  }

  void _iniciarCambioProgreso(double ratio) {
    if (!_estaInicializado || _estaSaliendo) return;
    _arrastrandoScrubber = true;
    _cancelarSaltoPendienteYReiniciar();
    _temporizadorOcultarControles?.cancel();
    final duracionMs = _reproductor.state.duration.inMilliseconds;
    _controladorVistaPrevia.alIniciarArrastre(ratio, duracionMs);
  }

  /// Actualiza la burbuja de vista previa en tiempo real sin interrumpir el video principal.
  void _cambiarProgreso(double ratio) {
    if (!_estaInicializado || _estaSaliendo) return;
    _arrastrandoScrubber = true;
    final duracionMs = _reproductor.state.duration.inMilliseconds;
    final ratioEfectivo = _controladorVistaPrevia.alCambiarProgreso(
      ratio,
      duracionMs,
    );
    final objetivoMs = (ratioEfectivo * duracionMs).round();
    _posicionSeekArrastreMs = objetivoMs;
    _actualizarProgreso(posicionMs: objetivoMs);
  }

  Future<void> _finalizarCambioProgreso(double ratio) async {
    if (!_estaInicializado || _estaSaliendo) return;
    _arrastrandoScrubber = false;
    final duracionMs = _reproductor.state.duration.inMilliseconds;
    final objetivoMs = _controladorVistaPrevia.alFinalizarArrastre(
      ratioFallback: ratio,
      duracionMs: duracionMs,
    );
    _actualizarProgreso(posicionMs: objetivoMs);
    // Salto exacto al soltar la barra para aterrizar en el segundo elegido.
    _despacharSeek(objetivoMs, exacto: true);
    _programarGuardadoTrasSeek(objetivoMs);
    _reiniciarTemporizadorOcultarControles();
  }

  /// Temporizador para ocultar automáticamente los controles tras inactividad.
  void _reiniciarTemporizadorOcultarControles() {
    _temporizadorOcultarControles?.cancel();
    if (_mostrarControles && !_pantallaBloqueada && !_estaSaliendo) {
      final esperaOcultar = ServicioPreferencias
              .estiloControlesReproductorNotifier
              .value
              .esMinimalista
          ? const Duration(seconds: 3)
          : const Duration(seconds: 4);
      _temporizadorOcultarControles = Timer(esperaOcultar, () {
        if (mounted && !_estaSaliendo) {
          _mostrarControles = false;
          _sincronizarModoBarrasSistema();
        }
      });
    }
  }

  /// Sincroniza las barras del sistema (notificaciones superior y navegación inferior)
  /// con la visibilidad de los controles.
  /// Si los controles son visibles, muestra ambas barras del sistema (hora, batería y navegación).
  /// Si los controles se ocultan, entra en inmersión total ocultando ambas barras.
  void _sincronizarModoBarrasSistema({bool diferido = true}) {
    _temporizadorSincronizarBarras?.cancel();
    if (_estaSaliendo || ServicioPipNativo.estaEnPip) return;

    void aplicar() {
      if (!mounted || _estaSaliendo || ServicioPipNativo.estaEnPip) return;
      if (_mostrarControles && !_pantallaBloqueada) {
        SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.edgeToEdge,
          overlays: SystemUiOverlay.values,
        );
        SystemChrome.setSystemUIOverlayStyle(
          const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
          ),
        );
      } else {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      }
    }

    if (!diferido) {
      aplicar();
      return;
    }

    // Espera a que termine el FadeTransition del HUD (110–130 ms) para evitar
    // que los eventos WindowInsets de Android provoquen re-layout a mitad del fade.
    final retraso = (_mostrarControles && !_pantallaBloqueada)
        ? const Duration(milliseconds: 125)
        : const Duration(milliseconds: 150);
    _temporizadorSincronizarBarras = Timer(retraso, aplicar);
  }

  bool _obtenerEsHorizontalActual() {
    try {
      final physicalSize = View.of(context).physicalSize;
      if (physicalSize.width > 0 && physicalSize.height > 0) {
        return physicalSize.width > physicalSize.height;
      }
    } catch (_) {}
    try {
      final size = MediaQuery.sizeOf(context);
      if (size.width > 0 && size.height > 0) {
        return size.width > size.height;
      }
    } catch (_) {}
    return _estaEnHorizontal;
  }

  void _alTocarPantalla() {
    if (_estaSaliendo) return;
    if (_pantallaBloqueada) {
      setState(() {
        _mostrarBotonDesbloqueo = !_mostrarBotonDesbloqueo;
      });
      if (_mostrarBotonDesbloqueo) {
        _reiniciarTemporizadorBotonDesbloqueo();
      } else {
        _temporizadorOcultarBotonDesbloqueo?.cancel();
      }
      return;
    }
    _alternarVisibilidadControles();
  }

  void _alternarVisibilidadControles() {
    if (_estaSaliendo || _pantallaBloqueada) return;
    _mostrarControles = !_mostrarControles;
    _sincronizarModoBarrasSistema();
    if (_mostrarControles) {
      _sincronizarEstadoInterfaz();
      _reiniciarTemporizadorOcultarControles();
    }
  }

  /// Alterna el modo de orientación horizontal / vertical.
  Future<void> _alternarOrientacion() async {
    if (_pantallaBloqueada) return;

    final esLandscape = _obtenerEsHorizontalActual();
    if (esLandscape) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    } else {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  /// Cambia la velocidad de reproducción en tiempo real sin bloquear el hilo UI.
  void _cambiarVelocidad(double nuevaVelocidad) {
    if (!_estaInicializado || _estaSaliendo) return;
    if ((_velocidadActual - nuevaVelocidad).abs() < 0.001) return;

    _velocidadActual = nuevaVelocidad;
    if (mounted) {
      setState(() {});
    }

    unawaited(
      _reproductor.setRate(nuevaVelocidad).catchError((_) {}),
    );

    _temporizadorGuardarVelocidad?.cancel();
    _temporizadorGuardarVelocidad = Timer(
      const Duration(milliseconds: 250),
      () {
        unawaited(
          ServicioPreferencias.guardarVelocidadPreferida(nuevaVelocidad)
              .catchError((_) {}),
        );
      },
    );
  }

  /// Activa temporalmente la velocidad rápida 2x (o 3x si ya está en 2x) al mantener pulsado estilo YouTube.
  void _alIniciarPulsacionLarga(LongPressStartDetails details) {
    if (_pantallaBloqueada || !_estaInicializado || _estaSaliendo) return;
    _forzarDespachoSaltoPendiente();
    _finalizarRafagaSalto();
    if (_reproductor.state.completed) return;
    if (_nivelZoomNotifier.value > 1.05) return;
    if (!_reproductor.state.playing) return;

    _velocidadPreviaAlMantener = _velocidadActual;
    final velocidadDestino = _velocidadActual < 2.0 ? 2.0 : 3.0;
    _velocidadRapidaDestino.value = velocidadDestino;
    _velocidadRapida2xActiva.value = true;

    _reproductor.setRate(velocidadDestino);
    HapticFeedback.mediumImpact();
  }

  /// Restaura la velocidad original al soltar la pulsación larga.
  void _alFinalizarPulsacionLarga() {
    if (!_velocidadRapida2xActiva.value) return;

    _velocidadRapida2xActiva.value = false;
    if (_estaInicializado && !_estaSaliendo) {
      _reproductor.setRate(_velocidadPreviaAlMantener);
    }
    HapticFeedback.lightImpact();
  }

  /// Cambia el modo de aspecto visual del video.
  void _cambiarAspecto(ModoRelacionAspecto nuevoAspecto) {
    _restablecerZoom(animado: false);
    setState(() {
      _aspectoActual = nuevoAspecto;
    });
  }

  Future<void> _establecerPropiedadMpvSegura(
    dynamic platform,
    String propiedad,
    String valor,
  ) async {
    try {
      await platform.setProperty(propiedad, valor);
    } catch (_) {}
  }

  Future<String> _leerPropiedadMpvSegura(
    dynamic platform,
    String propiedad,
  ) async {
    try {
      final dynamic valor = await platform.getProperty(propiedad);
      return valor?.toString() ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Programa lecturas diferidas de `track-list` por si el demuxer tarda unos
  /// milisegundos adicionales en descubrir todas las pistas de audio/subtítulos.
  void _programarReintentosDeteccionPistas(int idCarga) {
    _temporizadorReintentoPistas?.cancel();
    _temporizadorReintentoPistas = Timer(
      const Duration(milliseconds: 450),
      () {
        if (!mounted || _estaSaliendo || idCarga != _idCargaVideo) return;
        unawaited(_cargarPistasDesdeMotor());
        _temporizadorReintentoPistas = Timer(
          const Duration(milliseconds: 1200),
          () {
            if (!mounted || _estaSaliendo || idCarga != _idCargaVideo) return;
            unawaited(_cargarPistasDesdeMotor());
          },
        );
      },
    );
  }

  /// Lee de forma autoritativa las pistas de audio y subtítulos directamente
  /// desde libmpv (`track-list` JSON + fallback indexado + `aid`/`sid`) para
  /// evitar pérdidas tras `eof-reached`, cargas lentas o cambios de video.
  Future<void> _cargarPistasDesdeMotor({
    bool mostrarCarga = false,
    bool forzarReescaneoLocal = false,
  }) async {
    if (!mounted || _estaSaliendo || !_reproductorCreado) return;

    if (_consultandoPistas) {
      _consultaPistasPendiente = true;
      return;
    }

    _consultandoPistas = true;
    final idCargaActual = _idCargaVideo;
    final rutaObjetivo = _videoActual.ruta;

    if (mostrarCarga) {
      _estadoPistasNotifier.value = _estadoPistasNotifier.value.copiarCon(
        cargando: true,
      );
    }

    try {
      if (forzarReescaneoLocal) {
        await _buscarYCargarSubtitulosLocales(idCargaActual);
        if (!mounted ||
            _estaSaliendo ||
            idCargaActual != _idCargaVideo ||
            _videoActual.ruta != rutaObjetivo) {
          return;
        }
      }

      final dynamic platform = _reproductor.platform;
      String rawTrackList = '';
      String aidActual = '';
      String sidActual = '';
      List<Map<String, dynamic>>? pistasIndexadas;

      if (platform != null) {
        rawTrackList = await _leerPropiedadMpvSegura(platform, 'track-list');
        aidActual = await _leerPropiedadMpvSegura(platform, 'aid');
        sidActual = await _leerPropiedadMpvSegura(platform, 'sid');

        final sondeoJson = EstadoPistasReproductor.construirDesdeMpv(
          jsonTrackList: rawTrackList,
        );
        if (sondeoJson.pistasAudio.isEmpty &&
            sondeoJson.pistasSubtitulos.isEmpty) {
          final countStr = await _leerPropiedadMpvSegura(
            platform,
            'track-list/count',
          );
          final count = int.tryParse(countStr.trim()) ?? 0;
          if (count > 0) {
            final leidas = <Map<String, dynamic>>[];
            for (int i = 0; i < count; i++) {
              final tipo = (await _leerPropiedadMpvSegura(
                platform,
                'track-list/$i/type',
              )).trim();
              if (tipo != 'audio' && tipo != 'sub') continue;
              final id = await _leerPropiedadMpvSegura(
                platform,
                'track-list/$i/id',
              );
              final titulo = await _leerPropiedadMpvSegura(
                platform,
                'track-list/$i/title',
              );
              final lang = await _leerPropiedadMpvSegura(
                platform,
                'track-list/$i/lang',
              );
              final codec = await _leerPropiedadMpvSegura(
                platform,
                'track-list/$i/codec',
              );
              final selected = await _leerPropiedadMpvSegura(
                platform,
                'track-list/$i/selected',
              );
              final isDefault = await _leerPropiedadMpvSegura(
                platform,
                'track-list/$i/default',
              );
              final forced = await _leerPropiedadMpvSegura(
                platform,
                'track-list/$i/forced',
              );
              final external = await _leerPropiedadMpvSegura(
                platform,
                'track-list/$i/external',
              );
              final externalFilename = await _leerPropiedadMpvSegura(
                platform,
                'track-list/$i/external-filename',
              );
              final channels = await _leerPropiedadMpvSegura(
                platform,
                'track-list/$i/demux-channels',
              );
              final channelCount = await _leerPropiedadMpvSegura(
                platform,
                'track-list/$i/demux-channel-count',
              );
              final sampleRate = await _leerPropiedadMpvSegura(
                platform,
                'track-list/$i/demux-samplerate',
              );
              leidas.add({
                'type': tipo,
                'id': id,
                'title': titulo,
                'lang': lang,
                'codec': codec,
                'selected': selected,
                'default': isDefault,
                'forced': forced,
                'external': external,
                'external-filename': externalFilename,
                'demux-channels': channels,
                'demux-channel-count': channelCount,
                'demux-samplerate': sampleRate,
              });
            }
            pistasIndexadas = leidas;
          }
        }
      }

      if (!mounted ||
          _estaSaliendo ||
          idCargaActual != _idCargaVideo ||
          _videoActual.ruta != rutaObjetivo) {
        return;
      }

      final nuevoEstado = EstadoPistasReproductor.construirDesdeMpv(
        jsonTrackList: rawTrackList,
        pistasIndexadas: pistasIndexadas,
        aidActual: aidActual,
        sidActual: sidActual,
        tracksFallback: _reproductor.state.tracks,
        trackFallback: _reproductor.state.track,
        cargando: false,
      );
      _estadoPistasNotifier.value = nuevoEstado;

      // Habilitar renderizado nativo de libmpv únicamente cuando la pista activa
      // de subtítulo sea basada en imágenes (PGS/VobSub/DVB), evitando IPC
      // redundante sobre la tubería de subtítulos cuando no hubo cambio real.
      if (platform != null) {
        final subActiva = nuevoEstado.pistaSubtituloActiva;
        final valorSubVisibility =
            (subActiva?.esSubtituloImagen ?? false) ? 'yes' : 'no';
        if (_ultimaSubVisibilityAplicada != valorSubVisibility) {
          _ultimaSubVisibilityAplicada = valorSubVisibility;
          await _establecerPropiedadMpvSegura(
            platform,
            'sub-visibility',
            valorSubVisibility,
          );
        }
      }

      // Verificar una sola vez que libmpv coincida con la caché guardada
      // (si ya coincide desde pre-open no envía ningún comando, evitando cortes).
      await _reconciliarPistasGuardadasPostApertura(
        idCarga: idCargaActual,
        estadoActual: nuevoEstado,
        aidMpvActual: aidActual,
        sidMpvActual: sidActual,
      );
    } catch (_) {
      if (mounted && !_estaSaliendo && idCargaActual == _idCargaVideo) {
        _estadoPistasNotifier.value = _estadoPistasNotifier.value.copiarCon(
          cargando: false,
        );
      }
    } finally {
      _consultandoPistas = false;
      if (_consultaPistasPendiente && mounted && !_estaSaliendo) {
        _consultaPistasPendiente = false;
        unawaited(_cargarPistasDesdeMotor());
      }
    }
  }

  /// Prepara las propiedades de pistas antes de reabrir el mismo video (fallback
  /// a software o repetición desde el inicio) conservando audio y subtítulos.
  Future<void> _aplicarPropiedadesPistasPreReapertura(dynamic platform) async {
    _ultimaSubVisibilityAplicada = null;
    if (_configPistasGuardada?.subtituloEsExterno ?? false) {
      _restauracionSubtituloResuelta = false;
      _rutasSubtitulosExternosCargados.clear();
    }
    final props = LogicaPersistenciaPistas.calcularPropiedadesPreApertura(
      config: _configPistasGuardada,
      esAperturaInicial: false,
      subtituloExternoExiste: _subtituloExternoGuardadoExiste,
    );
    if (props.isEmpty) return;
    await Future.wait<void>([
      for (final entrada in props.entries)
        _establecerPropiedadMpvSegura(platform, entrada.key, entrada.value),
    ]);
    if (props.containsKey('sub-visibility')) {
      _ultimaSubVisibilityAplicada = props['sub-visibility'];
    }
  }

  /// Reconcilia una sola vez las pistas restauradas tras la apertura.
  /// En el caso normal (pistas incrustadas o desactivadas aplicadas pre-open),
  /// detecta que ya coinciden y no toca libmpv: cero cortes de audio ni
  /// parpadeos/trabado de subtítulos.
  Future<void> _reconciliarPistasGuardadasPostApertura({
    required int idCarga,
    required EstadoPistasReproductor estadoActual,
    required String aidMpvActual,
    required String sidMpvActual,
  }) async {
    if (_reconciliandoPistas ||
        !mounted ||
        _estaSaliendo ||
        !_reproductorCreado ||
        idCarga != _idCargaVideo) {
      return;
    }

    final config = _configPistasGuardada;
    if (config == null || !config.tienePersonalizacion) {
      _restauracionAudioResuelta = true;
      _restauracionSubtituloResuelta = true;
      return;
    }
    if (_restauracionAudioResuelta && _restauracionSubtituloResuelta) {
      return;
    }

    final motorListo =
        estadoActual.pistasAudio.isNotEmpty ||
        estadoActual.pistasSubtitulos.isNotEmpty ||
        _reproductor.state.duration > Duration.zero;

    final resultado = LogicaPersistenciaPistas.evaluarReconciliacionPostApertura(
      config: config,
      estadoActual: estadoActual,
      motorListo: motorListo,
      audioYaResuelto: _restauracionAudioResuelta,
      subtituloYaResuelto: _restauracionSubtituloResuelta,
      subtituloExternoExiste: _subtituloExternoGuardadoExiste,
      aidMpvActual: aidMpvActual,
      sidMpvActual: sidMpvActual,
    );

    _reconciliandoPistas = true;
    var seAplicoCambio = false;
    try {
      switch (resultado.accionAudio) {
        case AudioEsperandoPistas():
          break;
        case AudioYaCoincide():
          _restauracionAudioResuelta = true;
        case AudioSilenciar():
          _restauracionAudioResuelta = true;
          await _reproductor.setAudioTrack(AudioTrack.no());
          seAplicoCambio = true;
        case AudioAplicarPista(:final pista):
          _restauracionAudioResuelta = true;
          await _reproductor.setAudioTrack(pista.aAudioTrack());
          seAplicoCambio = true;
      }

      if (!mounted || _estaSaliendo || idCarga != _idCargaVideo) return;

      switch (resultado.accionSubtitulo) {
        case SubtituloEsperandoPistas():
          break;
        case SubtituloYaCoincide():
          _restauracionSubtituloResuelta = true;
        case SubtituloDesactivar():
          _restauracionSubtituloResuelta = true;
          final dynamic platform = _reproductor.platform;
          if (platform != null && _ultimaSubVisibilityAplicada != 'no') {
            _ultimaSubVisibilityAplicada = 'no';
            await _establecerPropiedadMpvSegura(
              platform,
              'sub-visibility',
              'no',
            );
          }
          await _reproductor.setSubtitleTrack(SubtitleTrack.no());
          seAplicoCambio = true;
        case SubtituloAplicarPista(:final pista):
          _restauracionSubtituloResuelta = true;
          final dynamic platform = _reproductor.platform;
          final vis = pista.esSubtituloImagen ? 'yes' : 'no';
          if (platform != null && _ultimaSubVisibilityAplicada != vis) {
            _ultimaSubVisibilityAplicada = vis;
            await _establecerPropiedadMpvSegura(
              platform,
              'sub-visibility',
              vis,
            );
          }
          await _reproductor.setSubtitleTrack(pista.aSubtitleTrack());
          seAplicoCambio = true;
        case SubtituloCargarExterno(:final rutaExterna, :final titulo):
          _restauracionSubtituloResuelta = true;
          final dynamic platform = _reproductor.platform;
          if (platform != null) {
            if (_ultimaSubVisibilityAplicada != 'no') {
              _ultimaSubVisibilityAplicada = 'no';
              await _establecerPropiedadMpvSegura(
                platform,
                'sub-visibility',
                'no',
              );
            }
            _rutasSubtitulosExternosCargados.add(
              LogicaPersistenciaPistas.normalizarRuta(rutaExterna),
            );
            await _ejecutarComandoMpvSeguro(
              platform,
              <String>['sub-add', rutaExterna, 'select', titulo],
            );
            seAplicoCambio = true;
          }
      }
    } catch (_) {
    } finally {
      _reconciliandoPistas = false;
    }

    if (seAplicoCambio &&
        mounted &&
        !_estaSaliendo &&
        idCarga == _idCargaVideo) {
      await Future<void>.delayed(const Duration(milliseconds: 110));
      if (mounted && !_estaSaliendo && idCarga == _idCargaVideo) {
        _consultaPistasPendiente = true;
      }
    }
  }

  /// Selecciona una pista de audio (o `null` para silenciar) y guarda la elección en caché.
  void _seleccionarPistaAudio(PistaMedia? pista) {
    if (!_estaInicializado || _estaSaliendo) return;
    final nuevoId = pista?.id ?? 'no';
    final estadoActual = _estadoPistasNotifier.value;

    final nuevaConfig = LogicaPersistenciaPistas.construirActualizacionAudio(
      previa: _configPistasGuardada,
      pista: pista,
      ahoraMs: DateTime.now().millisecondsSinceEpoch,
    );
    _configPistasGuardada = nuevaConfig;
    _restauracionAudioResuelta = true;
    // Si el usuario volvió a abrir un video marcado en "Visto" y personaliza pistas
    // (incluso en 00:00), evitar que al salir se sobreescriba como completado y borre la caché.
    if (_videoActual.estaCompletado && !_reproductor.state.completed) {
      _videoActual.estaCompletado = false;
      _progresoFinalizadoLimpiado = false;
    }
    unawaited(
      ServicioPreferencias.guardarConfiguracionPistasVideo(
        _videoActual.ruta,
        nuevaConfig,
      ).catchError((_) {}),
    );

    final yaActiva = pista == null
        ? estadoActual.audioSilenciado
        : (!estadoActual.audioSilenciado &&
              estadoActual.audioActivoId == nuevoId);
    if (yaActiva) return;

    _estadoPistasNotifier.value = estadoActual.copiarCon(
      audioActivoId: nuevoId,
    );
    unawaited(_aplicarPistaAudio(pista));
  }

  Future<void> _aplicarPistaAudio(PistaMedia? pista) async {
    try {
      await _reproductor.setAudioTrack(
        pista == null ? AudioTrack.no() : pista.aAudioTrack(),
      );
      await Future<void>.delayed(const Duration(milliseconds: 90));
      if (mounted && !_estaSaliendo) {
        unawaited(_cargarPistasDesdeMotor());
      }
    } catch (_) {}
  }

  /// Selecciona una pista de subtítulos (o `null` para desactivarlos) y guarda la elección en caché.
  void _seleccionarPistaSubtitulo(PistaMedia? pista) {
    if (!_estaInicializado || _estaSaliendo) return;
    final nuevoId = pista?.id ?? 'no';
    final estadoActual = _estadoPistasNotifier.value;

    final nuevaConfig =
        LogicaPersistenciaPistas.construirActualizacionSubtitulo(
          previa: _configPistasGuardada,
          pista: pista,
          ahoraMs: DateTime.now().millisecondsSinceEpoch,
        );
    _configPistasGuardada = nuevaConfig;
    _subtituloExternoGuardadoExiste = nuevaConfig.subtituloEsExterno;
    _restauracionSubtituloResuelta = true;
    if (_videoActual.estaCompletado && !_reproductor.state.completed) {
      _videoActual.estaCompletado = false;
      _progresoFinalizadoLimpiado = false;
    }
    unawaited(
      ServicioPreferencias.guardarConfiguracionPistasVideo(
        _videoActual.ruta,
        nuevaConfig,
      ).catchError((_) {}),
    );

    final yaActiva = pista == null
        ? !estadoActual.tieneSubtituloActivo
        : (estadoActual.tieneSubtituloActivo &&
              estadoActual.subtituloActivoId == nuevoId);
    if (yaActiva) return;

    _estadoPistasNotifier.value = estadoActual.copiarCon(
      subtituloActivoId: nuevoId,
    );
    unawaited(_aplicarPistaSubtitulo(pista));
  }

  Future<void> _aplicarPistaSubtitulo(PistaMedia? pista) async {
    try {
      final dynamic platform = _reproductor.platform;
      if (platform != null) {
        final valorVis = (pista?.esSubtituloImagen ?? false) ? 'yes' : 'no';
        if (_ultimaSubVisibilityAplicada != valorVis) {
          _ultimaSubVisibilityAplicada = valorVis;
          await _establecerPropiedadMpvSegura(
            platform,
            'sub-visibility',
            valorVis,
          );
        }
      }
      await _reproductor.setSubtitleTrack(
        pista == null ? SubtitleTrack.no() : pista.aSubtitleTrack(),
      );
      await Future<void>.delayed(const Duration(milliseconds: 90));
      if (mounted && !_estaSaliendo) {
        unawaited(_cargarPistasDesdeMotor());
      }
    } catch (_) {}
  }

  /// Oculta el HUD central de controles antes de desplegar un panel acoplado
  /// para evitar superposición visual sobre el video.
  ///
  /// Difiere el cambio de `SystemUiMode` unos ~170ms para evitar que Android
  /// dispare un relayout de `WindowInsets` justo en mitad de la animación
  /// deslizante de 150ms del panel lateral.
  void _ocultarControlesParaPanel() {
    _temporizadorOcultarControles?.cancel();
    final habiaTimerBarras = _temporizadorSincronizarBarras?.isActive ?? false;
    if (_mostrarControles || habiaTimerBarras) {
      if (_mostrarControles) {
        _mostrarControles = false;
      }
      _temporizadorSincronizarBarras?.cancel();
      _temporizadorSincronizarBarras = Timer(
        const Duration(milliseconds: 170),
        () {
          if (mounted && !_estaSaliendo && !_mostrarControles) {
            _sincronizarModoBarrasSistema();
          }
        },
      );
    }
  }

  /// Muestra el panel adaptativo de pistas de audio y subtítulos ocultando el
  /// HUD central mientras está abierto para evitar superposición visual.
  void _mostrarModalPistas() {
    if (!_estaInicializado || _estaSaliendo) return;
    _ocultarControlesParaPanel();

    final estadoActual = _estadoPistasNotifier.value;
    final yaTienePistas =
        estadoActual.pistasAudio.isNotEmpty ||
        estadoActual.pistasSubtitulos.isNotEmpty;
    if (yaTienePistas) {
      // Si ya tenemos pistas en memoria, diferir el refresco IPC con libmpv
      // hasta que termine la animación de entrada del panel (160ms).
      final idCargaObjetivo = _idCargaVideo;
      _temporizadorRefrescoPistasModal?.cancel();
      _temporizadorRefrescoPistasModal = Timer(
        const Duration(milliseconds: 160),
        () {
          if (mounted && !_estaSaliendo && idCargaObjetivo == _idCargaVideo) {
            unawaited(_cargarPistasDesdeMotor());
          }
        },
      );
    } else {
      unawaited(_cargarPistasDesdeMotor());
    }

    unawaited(
      ModalPistasAudioSubtitulos.mostrar(
        context,
        estadoPistasListenable: _estadoPistasNotifier,
        alSeleccionarAudio: _seleccionarPistaAudio,
        alSeleccionarSubtitulo: _seleccionarPistaSubtitulo,
        alCargarSubtituloExterno: _cargarSubtituloExterno,
        alAbrirSincronizacion: _mostrarModalSincronizacion,
        alCambiarEstiloSubtitulos: _cambiarEstiloSubtitulosEnVivo,
        alRecargarPistas: () => _cargarPistasDesdeMotor(
          mostrarCarga: true,
          forzarReescaneoLocal: true,
        ),
      ),
    );
  }

  /// Lee los capítulos/episodios incrustados en los metadatos del archivo mediante libmpv.
  Future<void> _cargarCapitulosDesdeMetadatos() async {
    if (!mounted || _estaSaliendo || !_reproductorCreado) return;
    final rutaObjetivo = _videoActual.ruta;
    try {
      final dynamic platform = _reproductor.platform;
      if (platform == null) return;

      final String rawJson = await platform.getProperty('chapter-list');
      var capitulos = CapituloVideo.parsearDesdeJsonMpv(rawJson);

      if (capitulos.isEmpty) {
        final String countStr = await platform.getProperty('chapters');
        final count = int.tryParse(countStr.trim()) ?? 0;
        if (count > 0) {
          final leidos = <CapituloVideo>[];
          for (int i = 0; i < count; i++) {
            final titleStr = (await platform.getProperty(
              'chapter-list/$i/title',
            )).toString().trim();
            final timeStr = (await platform.getProperty(
              'chapter-list/$i/time',
            )).toString().trim();
            final timeSec = double.tryParse(timeStr);
            if (timeSec == null || timeSec.isNaN || timeSec.isInfinite) {
              continue;
            }
            leidos.add(
              CapituloVideo(
                indice: leidos.length,
                titulo: titleStr.isNotEmpty ? titleStr : 'Capítulo ${i + 1}',
                inicioMs: (timeSec * 1000).round().clamp(0, 1 << 31),
              ),
            );
          }
          capitulos = leidos;
        }
      }

      if (!mounted || _estaSaliendo || _videoActual.ruta != rutaObjetivo) {
        return;
      }
      _capitulosNotifier.value = capitulos;
      _controladorVistaPrevia.actualizarCapitulos(capitulos);
      _actualizarCapituloSaltar(
        _reproductor.state.position.inMilliseconds,
        _reproductor.state.duration.inMilliseconds,
      );
    } catch (_) {}
  }

  void _actualizarCapituloSaltar(int posMs, int durMs) {
    if (!mounted || _estaSaliendo) return;
    final capitulos = _capitulosNotifier.value;
    final nuevo = capitulos.isEmpty
        ? null
        : CapituloVideo.capituloSaltarEnPosicion(
            capitulos: capitulos,
            posicionMs: posMs,
            duracionTotalMs: durMs,
            haySiguienteVideo: _indiceActual < _playlist.length - 1,
          );
    if (_capituloSaltarNotifier.value != nuevo) {
      _capituloSaltarNotifier.value = nuevo;
    }
  }

  /// Ejecuta el salto rápido estilo Crunchyroll (Skip Intro / Outro / Credits).
  void _ejecutarSaltoCapituloEspecial(CapituloSaltarActivo salto) {
    if (!_estaInicializado || _estaSaliendo) return;
    HapticFeedback.lightImpact();
    _capituloSaltarNotifier.value = null;

    if (salto.avanzaASiguienteVideo) {
      _reproducirSiguienteVideo();
      return;
    }

    final destinoMs = salto.destinoMs;
    if (destinoMs == null) return;

    final capitulos = _capitulosNotifier.value;
    final idxSiguiente = salto.capituloOrigen.indice + 1;
    if (idxSiguiente >= 0 &&
        idxSiguiente < capitulos.length &&
        capitulos[idxSiguiente].inicioMs == destinoMs) {
      _irACapitulo(capitulos[idxSiguiente]);
      return;
    }

    unawaited(_saltarATiempoMs(destinoMs));
  }

  Future<void> _saltarATiempoMs(int destinoMs) async {
    if (!_estaInicializado || _estaSaliendo) return;
    try {
      await _reproductor.seek(Duration(milliseconds: destinoMs));
      if (!mounted || _estaSaliendo) return;
      _registrarSeekManualYGuardar(destinoMs);
      _actualizarProgreso(posicionMs: destinoMs);
      _reiniciarTemporizadorOcultarControles();
    } catch (_) {}
  }

  /// Abre el panel acoplado "Ir al capítulo..." con todos los episodios del video.
  void _mostrarModalCapitulos() {
    if (!_estaInicializado || _estaSaliendo) return;
    _ocultarControlesParaPanel();
    final capitulos = _capitulosNotifier.value;
    final indiceActual = CapituloVideo.indiceEnPosicion(
      capitulos,
      _reproductor.state.position.inMilliseconds,
    );
    unawaited(
      ModalCapitulos.mostrar(
        context,
        capitulos: capitulos,
        indiceActual: indiceActual,
        alSeleccionarCapitulo: _irACapitulo,
      ),
    );
  }

  /// Salta al capítulo seleccionado sin exponer un Future al árbol de widgets.
  void _irACapitulo(CapituloVideo capitulo) {
    unawaited(_saltarACapitulo(capitulo));
  }

  Future<void> _saltarACapitulo(CapituloVideo capitulo) async {
    if (!_estaInicializado || _estaSaliendo) return;
    try {
      await _reproductor.seek(Duration(milliseconds: capitulo.inicioMs));
      if (!mounted || _estaSaliendo) return;
      _registrarSeekManualYGuardar(capitulo.inicioMs);
      _actualizarProgreso(posicionMs: capitulo.inicioMs);
      _actualizarCapituloSaltar(
        capitulo.inicioMs,
        _reproductor.state.duration.inMilliseconds,
      );
      _mostrarOSDCapitulo(capitulo);
      _reiniciarTemporizadorOcultarControles();
    } catch (_) {}
  }

  /// Avanza directamente al siguiente capítulo disponible en los metadatos.
  void _irASiguienteCapitulo() {
    if (!_estaInicializado || _estaSaliendo) return;
    final capitulos = _capitulosNotifier.value;
    if (capitulos.isEmpty) return;

    final indiceActual = CapituloVideo.indiceEnPosicion(
      capitulos,
      _reproductor.state.position.inMilliseconds,
    );
    final siguienteIndice = indiceActual < 0 ? 0 : indiceActual + 1;
    if (siguienteIndice < capitulos.length) {
      _irACapitulo(capitulos[siguienteIndice]);
    }
  }

  void _mostrarOSDCapitulo(CapituloVideo capitulo) {
    _tipoGestoActual = TipoGestoOSD.capitulo;
    _tituloCapituloOSD = capitulo.titulo;
    _indiceCapituloOSD = capitulo.indice + 1;
    _posicionSeekArrastreMs = capitulo.inicioMs;
    _notificarCambioOSD();
    _programarOcultarOSD();
  }

  /// Alterna el bloqueo de pantalla y ancla o libera la orientación.
  Future<void> _alternarBloqueo() async {
    HapticFeedback.mediumImpact();
    _forzarDespachoSaltoPendiente();
    _finalizarRafagaSalto();
    _temporizadorOcultarControles?.cancel();
    _temporizadorOcultarOSD?.cancel();
    _temporizadorOcultarBotonDesbloqueo?.cancel();

    final nuevoEstadoBloqueado = !_pantallaBloqueada;

    if (nuevoEstadoBloqueado) {
      // ANCLAR: Congela la orientación real en que está la pantalla ahora mismo
      final esLandscape = _obtenerEsHorizontalActual();
      if (esLandscape) {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      } else {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
      }
    }
    // Al desbloquear: se mantiene la orientación en la que estaba (horizontal o vertical)
    // sin forzar ningún giro, mostrando simplemente los controles de nuevo.

    if (!mounted) return;
    _mostrarControles = !nuevoEstadoBloqueado;
    setState(() {
      _pantallaBloqueada = nuevoEstadoBloqueado;
      _mostrarBotonDesbloqueo = nuevoEstadoBloqueado;
    });
    _sincronizarModoBarrasSistema();

    if (nuevoEstadoBloqueado) {
      _reiniciarTemporizadorBotonDesbloqueo();
    } else {
      _sincronizarEstadoInterfaz();
      _reiniciarTemporizadorOcultarControles();
    }
  }

  void _reiniciarTemporizadorBotonDesbloqueo() {
    _temporizadorOcultarBotonDesbloqueo?.cancel();
    if (_pantallaBloqueada && _mostrarBotonDesbloqueo && !_estaSaliendo) {
      _temporizadorOcultarBotonDesbloqueo = Timer(
        const Duration(milliseconds: 3200),
        () {
          if (mounted && _pantallaBloqueada && !_estaSaliendo) {
            setState(() {
              _mostrarBotonDesbloqueo = false;
            });
          }
        },
      );
    }
  }

  /// Restablece la orientación completamente libre controlada por sensores.
  Future<void> _liberarOrientacion() async {
    if (_pantallaBloqueada) return;
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitDown,
    ]);
  }

  // =================== FUNCIONALIDADES PRO AVANZADAS ===================

  /// Captura instantánea de fotograma con máxima resolución y guardado local.
  Future<void> _capturarPantalla() async {
    if (!_estaInicializado || _estaSaliendo) return;
    try {
      final Uint8List? bytes = await _reproductor.screenshot(
        format: 'image/jpeg',
      );
      if (bytes == null || !mounted) return;

      Directory? directorio;
      if (Platform.isAndroid) {
        directorio = Directory('/storage/emulated/0/Pictures/ReproductorMP4');
        if (!await directorio.exists()) {
          try {
            await directorio.create(recursive: true);
          } catch (_) {
            directorio = await getExternalStorageDirectory();
          }
        }
      } else {
        directorio = await getApplicationDocumentsDirectory();
      }

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final nombreArchivo = 'Captura_$timestamp.jpg';
      final archivoGuardado = File('${directorio!.path}/$nombreArchivo');
      await archivoGuardado.writeAsBytes(bytes);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                Icons.check_circle_rounded,
                color: ColoresApp.acentoPrimario,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Captura guardada en Fotos: $nombreArchivo',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
          backgroundColor: ColoresApp.fondoTarjeta,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Error al capturar pantalla: $e',
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.red.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// Muestra el panel acoplado de temporizador de apagado.
  void _mostrarModalTemporizador() {
    if (_estaSaliendo) return;
    _ocultarControlesParaPanel();
    unawaited(
      ModalTemporizadorApagado.mostrar(
        context,
        segundosRestantes: _segundosRestantesApagado,
        apagarAlTerminarVideo: _apagarAlTerminarVideo,
        alSeleccionarMinutos: (minutos) {
          _configurarTemporizadorApagado(minutos: minutos);
        },
        alAlternarFinVideo: (activo) {
          _configurarTemporizadorApagado(alFinalizar: activo);
        },
      ),
    );
  }

  void _configurarTemporizadorApagado({
    int? minutos,
    bool alFinalizar = false,
  }) {
    _cancelarTemporizadorApagado();
    if (alFinalizar) {
      setState(() {
        _apagarAlTerminarVideo = true;
        _segundosRestantesApagado = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'La reproducción se detendrá al finalizar el video actual',
          ),
          backgroundColor: ColoresApp.fondoTarjeta,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (minutos != null && minutos > 0) {
      final segundosTotales = minutos * 60;
      setState(() {
        _apagarAlTerminarVideo = false;
        _segundosRestantesApagado = segundosTotales;
      });

      _temporizadorApagadoTimer = Timer.periodic(const Duration(seconds: 1), (
        timer,
      ) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (_segundosRestantesApagado == null ||
            _segundosRestantesApagado! <= 1) {
          timer.cancel();
          setState(() {
            _segundosRestantesApagado = null;
          });
          if (_reproductorCreado && _reproductor.state.playing) {
            _reproductor.pause();
          }
          _manejarSalida();
        } else {
          _segundosRestantesApagado = _segundosRestantesApagado! - 1;
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Temporizador configurado para $minutos minutos'),
          backgroundColor: ColoresApp.fondoTarjeta,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _cancelarTemporizadorApagado() {
    _temporizadorApagadoTimer?.cancel();
    _temporizadorApagadoTimer = null;
    setState(() {
      _segundosRestantesApagado = null;
      _apagarAlTerminarVideo = false;
    });
  }

  /// Muestra el panel acoplado de amplificador de audio y Modo Noche sin tapar el video.
  void _mostrarModalAmplificadorAudio() {
    if (!_estaInicializado || _estaSaliendo) return;
    _ocultarControlesParaPanel();
    unawaited(
      ModalAmplificadorAudio.mostrar(
        context,
        boostActual: _boostAudioActual,
        boostEnGestoHabilitado: _boostEnGestoHabilitado,
        modoNocheActivo: ServicioPreferencias.modoNocheAudioNotifier.value,
        alCambiarBoost: _cambiarBoostAudioManual,
        alCambiarBoostEnGesto: _cambiarBoostEnGestoHabilitado,
        alCambiarModoNoche: _cambiarModoNocheAudio,
      ),
    );
  }

  void _alCambiarEstilizadoSubtitulosGlobal() {
    if (!mounted || _estaSaliendo) return;
    unawaited(_aplicarEstiloSubtitulosAlMotor());
  }

  void _alCambiarModoNocheGlobal() {
    if (!mounted || _estaSaliendo) return;
    final activo = ServicioPreferencias.modoNocheAudioNotifier.value;
    setState(() {});
    unawaited(_aplicarModoNocheAlMotor(activo, animado: true));
  }

  void _cambiarEstiloSubtitulosEnVivo(EstiloSubtitulos nuevoEstilo) {
    unawaited(_aplicarEstiloSubtitulosAlMotor(estiloForzado: nuevoEstilo));
  }

  /// Aplica el estilo de subtítulos configurado (o los valores nativos si el ajuste está desactivado).
  Future<void> _aplicarEstiloSubtitulosAlMotor({
    EstiloSubtitulos? estiloForzado,
  }) async {
    if (!_reproductorCreado || _estaSaliendo) return;
    try {
      final dynamic platform = _reproductor.platform;
      if (platform == null) return;
      final habilitado =
          ServicioPreferencias.estilizadoSubtitulosNotifier.value;
      final propiedades = habilitado
          ? (estiloForzado ?? ServicioPreferencias.estiloSubtitulosNotifier.value)
                .aPropiedadesMpv()
          : EstiloSubtitulos.propiedadesMpvPorDefecto();
      await Future.wait<void>([
        for (final entrada in propiedades.entries)
          _establecerPropiedadMpvSegura(platform, entrada.key, entrada.value),
      ]);
    } catch (_) {}
  }

  void _cambiarModoNocheAudio(bool activo) {
    final yaIgual = ServicioPreferencias.modoNocheAudioNotifier.value == activo;
    unawaited(
      ServicioPreferencias.guardarModoNocheAudio(activo).catchError((_) {}),
    );
    // `guardarModoNocheAudio` notifica a `_alCambiarModoNocheGlobal` cuando cambia el valor;
    // solo despachamos directamente si el notificador ya tenía ese mismo valor.
    if (yaIgual) {
      unawaited(_aplicarModoNocheAlMotor(activo, animado: true));
    }
    if (mounted) {
      setState(() {});
    }
  }

  /// Activa o desactiva el Modo Noche en `libmpv` modulando las ganancias de la
  /// cadena persistente (`@noche_bajos`, `@noche_voces`, `@noche_agudos`) con
  /// `af-command` y una rampa suave (~180 ms), eliminando el corte de audio que
  /// ocurre al reconstruir la propiedad `af`.
  Future<void> _aplicarModoNocheAlMotor(
    bool activo, {
    bool animado = true,
  }) async {
    if (!_reproductorCreado || _estaSaliendo || !_cadenaModoNocheDisponible) {
      return;
    }
    final dynamic platform = _reproductor.platform;
    if (platform == null) return;

    final double objetivo = activo ? 1.0 : 0.0;
    final int idTransicion = ++_idTransicionModoNoche;

    if (!activo && !_cadenaModoNocheMontada) {
      _intensidadModoNocheActual = 0.0;
      return;
    }

    if (activo && !_cadenaModoNocheMontada) {
      await _establecerPropiedadMpvSegura(
        platform,
        'af',
        LogicaModoNocheAudio.construirCadenaAf(intensidad: 0.0),
      );
      if (!mounted ||
          _estaSaliendo ||
          !_reproductorCreado ||
          !_cadenaModoNocheDisponible ||
          idTransicion != _idTransicionModoNoche) {
        return;
      }
      _cadenaModoNocheMontada = true;
      _intensidadModoNocheActual = 0.0;
    }

    Future<void> enviarGanancias(double intensidad) async {
      final comandos = LogicaModoNocheAudio.construirComandosGanancia(
        intensidad,
      );
      await Future.wait<void>([
        for (final cmd in comandos)
          _ejecutarComandoMpvSeguro(platform, cmd),
      ]);
      _intensidadModoNocheActual = intensidad;
    }

    if (!animado || (_intensidadModoNocheActual - objetivo).abs() < 0.001) {
      await enviarGanancias(objetivo);
      return;
    }

    final pasos = LogicaModoNocheAudio.generarPasosRampa(
      inicio: _intensidadModoNocheActual,
      fin: objetivo,
    );

    for (var i = 0; i < pasos.length; i++) {
      if (!mounted ||
          _estaSaliendo ||
          !_reproductorCreado ||
          !_cadenaModoNocheDisponible ||
          idTransicion != _idTransicionModoNoche) {
        return;
      }
      await enviarGanancias(pasos[i]);
      if (i < pasos.length - 1) {
        await Future<void>.delayed(LogicaModoNocheAudio.intervaloPasoRampa);
      }
    }
  }

  Future<void> _ejecutarComandoMpvSeguro(
    dynamic platform,
    List<String> comando,
  ) async {
    try {
      await platform.command(comando);
    } catch (_) {}
  }

  void _cambiarBoostAudioManual(double nuevoBoost) {
    final normalizado = LogicaAmplificadorAudio.normalizarBoost(nuevoBoost);
    setState(() {
      _boostAudioActual = normalizado;
      _valorVolumenActual = LogicaAmplificadorAudio.estaActivo(normalizado)
          ? normalizado
          : _volumenSistemaActual;
    });
    unawaited(_aplicarBoostAudioAlMotor(normalizado));
  }

  void _cambiarBoostEnGestoHabilitado(bool habilitado) {
    _boostEnGestoHabilitado = habilitado;
    unawaited(
      ServicioPreferencias.guardarBoostAudioEnGesto(
        habilitado,
      ).catchError((_) {}),
    );
  }

  /// Aplica la amplificación por software en `libmpv` mediante cola single-flight
  /// para evitar saturar el canal nativo durante gestos a 144Hz.
  Future<void> _aplicarBoostAudioAlMotor(double boost) async {
    if (!_reproductorCreado || _estaSaliendo) return;
    final objetivoMpv = LogicaAmplificadorAudio.aVolumenMpv(boost);
    if ((objetivoMpv - _ultimoVolumenMpvAplicado).abs() < 0.5 &&
        !_aplicandoBoostMotor) {
      return;
    }

    _boostPendienteMotor = objetivoMpv;
    if (_aplicandoBoostMotor) return;
    _aplicandoBoostMotor = true;

    try {
      final dynamic platform = _reproductor.platform;
      if (platform != null) {
        try {
          await platform.setProperty('volume-max', '200');
        } catch (_) {}
      }

      while (_boostPendienteMotor != null && !_estaSaliendo) {
        final siguiente = _boostPendienteMotor!;
        _boostPendienteMotor = null;
        if ((siguiente - _ultimoVolumenMpvAplicado).abs() < 0.5) continue;
        try {
          await _reproductor.setVolume(siguiente);
          _ultimoVolumenMpvAplicado = siguiente;
        } catch (_) {}
      }
    } finally {
      _aplicandoBoostMotor = false;
    }
  }

  void _mostrarModalSincronizacion() {
    if (!_estaInicializado || _estaSaliendo) return;
    _ocultarControlesParaPanel();
    unawaited(
      ModalSincronizacionPistas.mostrar(
        context,
        desfaseSubtitulosSegundos: _desfaseSubtitulosSegundos,
        desfaseAudioSegundos: _desfaseAudioSegundos,
        alCambiarDesfaseSubtitulos: _cambiarDesfaseSubtitulos,
        alCambiarDesfaseAudio: _cambiarDesfaseAudio,
      ),
    );
  }

  Future<void> _cambiarDesfaseSubtitulos(double desfaseSegundos) async {
    setState(() {
      _desfaseSubtitulosSegundos = desfaseSegundos;
    });
    await ServicioPreferencias.guardarDesfaseSubtitulos(desfaseSegundos);
    try {
      final dynamic platform = _reproductor.platform;
      if (platform != null) {
        await platform.setProperty(
          'sub-delay',
          desfaseSegundos.toStringAsFixed(3),
        );
      }
    } catch (_) {}
  }

  Future<void> _cambiarDesfaseAudio(double desfaseSegundos) async {
    setState(() {
      _desfaseAudioSegundos = desfaseSegundos;
    });
    await ServicioPreferencias.guardarDesfaseAudio(desfaseSegundos);
    try {
      final dynamic platform = _reproductor.platform;
      if (platform != null) {
        await platform.setProperty(
          'audio-delay',
          desfaseSegundos.toStringAsFixed(3),
        );
      }
    } catch (_) {}
  }

  Future<void> _cargarSubtituloExterno() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['srt', 'vtt', 'ass', 'ssa', 'sub'],
      );
      if (result != null && result.files.single.path != null) {
        final rutaSub = result.files.single.path!;
        final nombreSub = result.files.single.name;
        final dynamic platform = _reproductor.platform;
        if (platform != null && _ultimaSubVisibilityAplicada != 'no') {
          _ultimaSubVisibilityAplicada = 'no';
          await _establecerPropiedadMpvSegura(platform, 'sub-visibility', 'no');
        }
        final track = SubtitleTrack.uri(rutaSub, title: nombreSub);
        await _reproductor.setSubtitleTrack(track);
        _rutasSubtitulosExternosCargados.add(
          LogicaPersistenciaPistas.normalizarRuta(rutaSub),
        );
        final nuevaConfig =
            LogicaPersistenciaPistas.construirActualizacionSubtituloExterno(
              previa: _configPistasGuardada,
              rutaExterna: rutaSub,
              titulo: nombreSub,
              ahoraMs: DateTime.now().millisecondsSinceEpoch,
            );
        _configPistasGuardada = nuevaConfig;
        _subtituloExternoGuardadoExiste = true;
        _restauracionSubtituloResuelta = true;
        if (_videoActual.estaCompletado && !_reproductor.state.completed) {
          _videoActual.estaCompletado = false;
          _progresoFinalizadoLimpiado = false;
        }
        unawaited(
          ServicioPreferencias.guardarConfiguracionPistasVideo(
            _videoActual.ruta,
            nuevaConfig,
          ).catchError((_) {}),
        );
        await Future<void>.delayed(const Duration(milliseconds: 120));
        if (mounted && !_estaSaliendo) {
          unawaited(_cargarPistasDesdeMotor());
        }

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Subtítulo cargado: $nombreSub'),
            backgroundColor: ColoresApp.fondoTarjeta,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar subtítulo: $e'),
          backgroundColor: Colors.red.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// Descubre subtítulos locales compañeros que coincidan estrictamente con el
  /// video actual y los añade a libmpv sin duplicar ni sobrescribir pistas incrustadas.
  Future<void> _buscarYCargarSubtitulosLocales(int idCarga) async {
    try {
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (!mounted || _estaSaliendo || idCarga != _idCargaVideo) return;

      final rutaVideo = _videoActual.ruta;
      final candidatos =
          await ServicioAlmacenamientoVideo.buscarSubtitulosLocales(rutaVideo);
      if (candidatos.isEmpty ||
          !mounted ||
          _estaSaliendo ||
          idCarga != _idCargaVideo) {
        return;
      }

      final nombreBaseVideo = rutaVideo.split(Platform.pathSeparator).last;
      final puntoVideo = nombreBaseVideo.lastIndexOf('.');
      final baseVideo = (puntoVideo != -1
              ? nombreBaseVideo.substring(0, puntoVideo)
              : nombreBaseVideo)
          .toLowerCase();

      // Filtrar coincidencias estrictas: el subtítulo debe empezar por el nombre
      // exacto del video (ej. `Video.srt`, `Video.es.srt`, `Video_latino.ass`),
      // evitando falsos positivos de otros episodios en la misma carpeta.
      final coincidentes = candidatos.where((archivo) {
        final nombreSub = archivo.path.split(Platform.pathSeparator).last;
        final puntoSub = nombreSub.lastIndexOf('.');
        final baseSub = (puntoSub != -1
                ? nombreSub.substring(0, puntoSub)
                : nombreSub)
            .toLowerCase();
        if (baseSub == baseVideo) return true;
        if (!baseSub.startsWith(baseVideo)) return false;
        final resto = baseSub.substring(baseVideo.length);
        return resto.startsWith('.') ||
            resto.startsWith('_') ||
            resto.startsWith('-') ||
            resto.startsWith(' ');
      }).toList();

      if (coincidentes.isEmpty) return;

      // Evitar duplicar subtítulos que ya fueron cargados en libmpv o restaurados desde caché.
      final rutasYaCargadas = <String>{
        ..._rutasSubtitulosExternosCargados,
        ..._estadoPistasNotifier.value.pistasSubtitulos
            .map((p) => p.rutaExterna)
            .whereType<String>()
            .map(LogicaPersistenciaPistas.normalizarRuta),
      };

      final dynamic platform = _reproductor.platform;
      if (platform == null) return;

      bool seAnadioAlguno = false;
      for (final archivo in coincidentes) {
        if (!mounted || _estaSaliendo || idCarga != _idCargaVideo) return;
        final rutaNormalizada = LogicaPersistenciaPistas.normalizarRuta(
          archivo.path,
        );
        if (rutasYaCargadas.contains(rutaNormalizada)) continue;

        final nombre = archivo.path.split(Platform.pathSeparator).last;
        try {
          // `auto` añade el subtítulo a la lista sin expulsar pistas incrustadas ni cambiar la selección activa.
          await platform.command(['sub-add', archivo.path, 'auto', nombre]);
          rutasYaCargadas.add(rutaNormalizada);
          _rutasSubtitulosExternosCargados.add(rutaNormalizada);
          seAnadioAlguno = true;
        } catch (_) {}
      }

      if (seAnadioAlguno &&
          mounted &&
          !_estaSaliendo &&
          idCarga == _idCargaVideo) {
        unawaited(_cargarPistasDesdeMotor());
      }
    } catch (_) {}
  }

  void _marcarPuntoBucleA() {
    if (!_estaInicializado || _estaSaliendo) return;
    final posMs = _reproductor.state.position.inMilliseconds;
    setState(() {
      _buclePuntoA = posMs;
      if (_buclePuntoB != null && _buclePuntoB! <= _buclePuntoA!) {
        _buclePuntoB = null;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Punto A marcado en ${_formatearTiempoMs(posMs)}'),
        backgroundColor: ColoresApp.fondoTarjeta,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _marcarPuntoBucleB() {
    if (!_estaInicializado || _estaSaliendo) return;
    final posMs = _reproductor.state.position.inMilliseconds;
    if (_buclePuntoA == null) {
      _marcarPuntoBucleA();
      return;
    }
    if (posMs <= _buclePuntoA!) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('El punto B debe ser posterior al punto A'),
          backgroundColor: Colors.red.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _buclePuntoB = posMs;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Bucle A-B activo: ${_formatearTiempoMs(_buclePuntoA!)} ➔ ${_formatearTiempoMs(posMs)}',
        ),
        backgroundColor: ColoresApp.fondoTarjeta,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _limpiarBucleAB() {
    setState(() {
      _buclePuntoA = null;
      _buclePuntoB = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Bucle A-B desactivado'),
        backgroundColor: ColoresApp.fondoTarjeta,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _formatearTiempoMs(int ms) {
    final d = Duration(milliseconds: ms);
    final horas = d.inHours;
    final minutos = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final segundos = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (horas > 0) {
      return '$horas:$minutos:$segundos';
    }
    return '$minutos:$segundos';
  }

  void _mostrarHojaPlaylist() {
    if (_estaSaliendo) return;
    _ocultarControlesParaPanel();
    if (_estaInicializado && _indiceActual >= 0 && _indiceActual < _playlist.length) {
      final posMs = _reproductor.state.position.inMilliseconds;
      final durMs = _reproductor.state.duration.inMilliseconds;
      if (durMs > 0) {
        _videoActual.duracionTotalMs = durMs;
        _playlist[_indiceActual].duracionTotalMs = durMs;
      }
      if (posMs > 0) {
        _videoActual.posicionGuardadaMs = posMs;
        _playlist[_indiceActual].posicionGuardadaMs = posMs;
      }
    }
    HojaPlaylistReproductor.mostrar(
      context,
      listaVideos: _playlist,
      indiceActual: _indiceActual,
      reproduccionAutomatica: _reproduccionAutomatica,
      criterioOrden: ServicioPreferencias.criterioOrdenNotifier.value,
      alSeleccionarVideo: (video, _) {
        _cambiarDeVideo(video);
      },
      alAlternarReproduccionAutomatica: _alternarReproduccionAutomatica,
      alCambiarCriterioOrden: _cambiarOrdenPlaylist,
    );
  }

  void _alPulsarBotonListaVideos() {
    if (ServicioPreferencias.carruselMasVideosNotifier.value) {
      _mostrarCarruselMasVideos();
    } else {
      _mostrarHojaPlaylist();
    }
  }

  void _mostrarCarruselMasVideos() {
    if (_estaSaliendo ||
        _pantallaBloqueada ||
        _mostrandoCuentaRegresivaAutoplay) {
      return;
    }
    if (!ServicioPreferencias.carruselMasVideosNotifier.value) return;
    _ocultarControlesParaPanel();
    if (_estaInicializado &&
        _indiceActual >= 0 &&
        _indiceActual < _playlist.length) {
      final posMs = _reproductor.state.position.inMilliseconds;
      final durMs = _reproductor.state.duration.inMilliseconds;
      if (durMs > 0) {
        _videoActual.duracionTotalMs = durMs;
        _playlist[_indiceActual].duracionTotalMs = durMs;
      }
      if (posMs > 0) {
        _videoActual.posicionGuardadaMs = posMs;
        _playlist[_indiceActual].posicionGuardadaMs = posMs;
      }
    }
    unawaited(
      CarruselMasVideosReproductor.mostrar(
        context,
        listaVideos: _playlist,
        indiceActual: _indiceActual,
        alSeleccionarVideo: (video, _) {
          _cambiarDeVideo(video);
        },
        alAbrirListaCompleta: _mostrarHojaPlaylist,
      ),
    );
  }

  void _cambiarOrdenPlaylist(CriterioOrdenVideos nuevoCriterio) {
    OrdenadorVideos.ordenarVideos(_playlist, nuevoCriterio);
    final nuevoIndice = _playlist.indexWhere((v) => v.ruta == _videoActual.ruta);
    setState(() {
      _indiceActual = nuevoIndice >= 0 ? nuevoIndice : 0;
    });
    GestorPipGlobal.instancia.playlist = _playlist;
    GestorPipGlobal.instancia.actualizarVideoActual(_videoActual, _indiceActual);
    unawaited(ServicioPreferencias.guardarCriterioOrdenVideos(nuevoCriterio));
  }

  void _iniciarCuentaRegresivaAutoplay() {
    if (_indiceActual >= _playlist.length - 1) return;
    _cancelarCuentaRegresivaAutoplay();

    final siguiente = _playlist[_indiceActual + 1];
    _siguienteVideoAutoplay = siguiente;
    _segundosRestantesAutoplayNotifier.value = 5;
    _mostrarControles = false;
    _mostrarAvisoSiguienteNotifier.value = false;
    setState(() {
      _mostrandoCuentaRegresivaAutoplay = true;
    });

    _temporizadorAutoplay = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _estaSaliendo) {
        timer.cancel();
        return;
      }
      if (_segundosRestantesAutoplayNotifier.value <= 1) {
        timer.cancel();
        _cancelarCuentaRegresivaAutoplay();
        _reproducirSiguienteVideo();
      } else {
        _segundosRestantesAutoplayNotifier.value--;
      }
    });
  }

  void _cancelarCuentaRegresivaAutoplay() {
    _temporizadorAutoplay?.cancel();
    _temporizadorAutoplay = null;
    if (_mostrandoCuentaRegresivaAutoplay) {
      setState(() {
        _mostrandoCuentaRegresivaAutoplay = false;
        _siguienteVideoAutoplay = null;
      });
    }
  }

  void _reproducirAhoraAutoplay() {
    _cancelarCuentaRegresivaAutoplay();
    _reproducirSiguienteVideo();
  }

  Future<void> _alternarReproduccionAutomatica(bool nuevoValor) async {
    await ServicioPreferencias.guardarReproduccionAutomatica(nuevoValor);
    if (mounted) {
      setState(() {
        _reproduccionAutomatica = nuevoValor;
      });
      if (!nuevoValor && _mostrandoCuentaRegresivaAutoplay) {
        _cancelarCuentaRegresivaAutoplay();
      }
    }
  }

  void _reproducirSiguienteVideo() {
    _cancelarCuentaRegresivaAutoplay();
    if (_indiceActual < _playlist.length - 1) {
      _cambiarDeVideo(_playlist[_indiceActual + 1]);
    }
  }

  void _reproducirVideoAnterior() {
    _cancelarCuentaRegresivaAutoplay();
    if (_indiceActual > 0) {
      _cambiarDeVideo(_playlist[_indiceActual - 1]);
    }
  }

  Future<void> _cambiarDeVideo(ModeloVideo nuevoVideo) async {
    if (_estaSaliendo) return;
    _cancelarCuentaRegresivaAutoplay();
    final rutaSaliente = _videoActual.ruta;
    // Guardar progreso del video saliente sin bloquear la apertura del siguiente.
    final guardadoSaliente = _guardarProgresoInmediato();
    PantallaReproductor.ultimoGuardadoFuture = guardadoSaliente;
    unawaited(guardadoSaliente.catchError((_) {}));
    if (!mounted || _estaSaliendo) return;

    _idCargaVideo++;
    _reanudacionAplicada = false;
    _progresoFinalizadoLimpiado = false;
    _objetivoReanudacionMs = 0;
    _ultimaPosicionValidaMs = 0;
    _usuarioHizoSeekManual = false;
    _estabaReproduciendoMotor = false;

    final nuevoIndice = _playlist.indexWhere((v) => v.ruta == nuevoVideo.ruta);
    _restablecerZoom(animado: false);
    _capitulosConsultadosTrasDuracion = false;
    _capitulosNotifier.value = const [];
    _capituloSaltarNotifier.value = null;
    _limpiarEstadoAvisoSiguiente();
    _pistasConsultadasTrasDuracion = false;
    _temporizadorReintentoPistas?.cancel();
    _temporizadorRefrescoPistasModal?.cancel();
    _estadoPistasNotifier.value = const EstadoPistasReproductor(cargando: true);
    _controladorVistaPrevia.actualizarCapitulos(const []);
    setState(() {
      _videoActual = nuevoVideo;
      if (nuevoIndice >= 0) _indiceActual = nuevoIndice;
      _estaInicializado = false;
      _tieneError = false;
      _mensajeError = '';
      _reintentadoConSoftware = false;
      _buclePuntoA = null;
      _buclePuntoB = null;
    });

    GestorPipGlobal.instancia.actualizarVideoActual(
      _videoActual,
      nuevoIndice >= 0 ? nuevoIndice : _indiceActual,
    );

    for (final s in _suscripciones) {
      s.cancel();
    }
    _suscripciones.clear();

    await _cargarYReproducirVideo(
      omitirEsperaEscritura: nuevoVideo.ruta != rutaSaliente,
    );
  }

  void _mostrarInformacionVideo() {
    if (_estaSaliendo) return;

    // Asegurar duración actualizada del reproductor si el modelo aún no la tenía
    final duracionMs = _reproductor.state.duration.inMilliseconds;
    if (duracionMs > 0 && _videoActual.duracionTotalMs <= 0) {
      _videoActual.duracionTotalMs = duracionMs;
    }

    int? ancho = _reproductor.state.width ??
        _reproductor.state.videoParams.w ??
        _reproductor.state.track.video.w;
    int? alto = _reproductor.state.height ??
        _reproductor.state.videoParams.h ??
        _reproductor.state.track.video.h;
    double? fps = _reproductor.state.track.video.fps;

    if ((fps == null || fps == 0) && _reproductor.state.tracks.video.isNotEmpty) {
      for (final t in _reproductor.state.tracks.video) {
        if (t.fps != null && t.fps! > 0) {
          fps = t.fps;
          break;
        }
      }
    }

    if ((ancho == null || alto == null) &&
        _reproductor.state.tracks.video.isNotEmpty) {
      for (final t in _reproductor.state.tracks.video) {
        if (t.w != null && t.h != null) {
          ancho ??= t.w;
          alto ??= t.h;
          break;
        }
      }
    }

    // Corregir dimensiones si el video tiene rotación física de 90° o 270°
    final rotacion = _reproductor.state.videoParams.rotate;
    if ((rotacion == 90 || rotacion == 270) && ancho != null && alto != null) {
      final temp = ancho;
      ancho = alto;
      alto = temp;
    }

    _ocultarControlesParaPanel();
    unawaited(
      DialogoInformacionVideo.mostrar(
        context,
        _videoActual,
        ancho: ancho,
        alto: alto,
        fps: fps,
      ),
    );
  }

  Future<void> _alternarFavorito() async {
    final esFav = await ServicioPreferencias.alternarFavorito(
      _videoActual.ruta,
    );
    setState(() {
      _videoActual.esFavorito = esFav;
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          esFav ? 'Añadido a favoritos ⭐' : 'Eliminado de favoritos',
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: ColoresApp.fondoTarjeta,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // =================== GESTOS TÁCTILES Y ZOOM MULTITÁCTIL ===================

  /// Crea una matriz 4x4 para transformación en GPU (escala y traslación) a 144 FPS sin jank.
  Matrix4 _crearMatrizTransformacion(double escala, Offset offset) {
    final matriz = Matrix4.identity();
    matriz.setEntry(0, 0, escala);
    matriz.setEntry(1, 1, escala);
    matriz.setEntry(0, 3, offset.dx);
    matriz.setEntry(1, 3, offset.dy);
    return matriz;
  }

  double _calcularEscalaRellenarActual(Size viewport) {
    final rect = _reproductorCreado ? _controladorVideo.rect.value : null;
    final double ancho = (rect != null && rect.width > 1.0)
        ? rect.width
        : (_reproductorCreado
            ? (_reproductor.state.width ?? 0).toDouble()
            : 0.0);
    final double alto = (rect != null && rect.height > 1.0)
        ? rect.height
        : (_reproductorCreado
            ? (_reproductor.state.height ?? 0).toDouble()
            : 0.0);
    return LogicaAcopleZoom.calcularEscalaRellenarPantalla(
      tamanoViewport: viewport,
      tamanoVideo: Size(ancho, alto),
      aspecto: _aspectoActual,
    );
  }

  /// Anima suavemente el zoom y el desplazamiento hacia un objetivo de acople
  /// (100% Original, Rellenar pantalla o reacomodo de bordes), respetando
  /// la preferencia de movimiento reducido del sistema.
  void _animarAcopleZoom({
    required double escalaObjetivo,
    required Offset offsetObjetivo,
    bool animado = true,
    String etiquetaOsd = '',
    bool mostrarOsd = true,
    bool emitirHaptico = false,
  }) {
    final reducirMovimiento =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _etiquetaZoomOSD = etiquetaOsd;

    if (emitirHaptico) {
      unawaited(HapticFeedback.selectionClick());
    }

    if (!animado || reducirMovimiento) {
      _controladorAnimacionResetZoom?.stop();
      _nivelZoomNotifier.value = escalaObjetivo;
      _offsetActual = offsetObjetivo;
      _matrizTransformacionZoom.value =
          (escalaObjetivo - 1.0).abs() < 0.001 && offsetObjetivo == Offset.zero
              ? Matrix4.identity()
              : _crearMatrizTransformacion(escalaObjetivo, offsetObjetivo);
      if (mostrarOsd) _mostrarOSDZoom(escalaObjetivo);
      return;
    }

    final escalaInicial = _nivelZoomNotifier.value;
    final offsetInicial = _offsetActual;

    _controladorAnimacionResetZoom?.dispose();
    final controlador = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _controladorAnimacionResetZoom = controlador;

    final animacion = CurvedAnimation(
      parent: controlador,
      curve: Curves.easeOutCubic,
    );

    animacion.addListener(() {
      if (!mounted) return;
      final t = animacion.value;
      final escalaActual = escalaInicial + (escalaObjetivo - escalaInicial) * t;
      final offsetActual = Offset(
        offsetInicial.dx + (offsetObjetivo.dx - offsetInicial.dx) * t,
        offsetInicial.dy + (offsetObjetivo.dy - offsetInicial.dy) * t,
      );
      _nivelZoomNotifier.value = escalaActual;
      _offsetActual = offsetActual;
      _matrizTransformacionZoom.value =
          _crearMatrizTransformacion(escalaActual, offsetActual);
    });

    controlador.forward().then((_) {
      if (!mounted || !identical(_controladorAnimacionResetZoom, controlador)) {
        return;
      }
      _nivelZoomNotifier.value = escalaObjetivo;
      _offsetActual = offsetObjetivo;
      _matrizTransformacionZoom.value =
          (escalaObjetivo - 1.0).abs() < 0.001 && offsetObjetivo == Offset.zero
              ? Matrix4.identity()
              : _crearMatrizTransformacion(escalaObjetivo, offsetObjetivo);
      if (mostrarOsd) _mostrarOSDZoom(escalaObjetivo);
    });
  }

  /// Restablece suavemente (con animación) o de inmediato el zoom a 1.0x y el desplazamiento a cero.
  void _restablecerZoom({bool animado = true}) {
    if ((_nivelZoomNotifier.value - 1.0).abs() <= 0.01 &&
        _offsetActual == Offset.zero) {
      return;
    }
    _animarAcopleZoom(
      escalaObjetivo: 1.0,
      offsetObjetivo: Offset.zero,
      animado: animado,
      etiquetaOsd: '',
      mostrarOsd: true,
      emitirHaptico: animado,
    );
  }

  void _mostrarOSDZoom(double nivel) {
    _temporizadorOcultarOSD?.cancel();
    _tipoGestoActual = TipoGestoOSD.zoom;
    _notificarCambioOSD();
    _programarOcultarOSD();
  }

  void _alIniciarEscala(
    ScaleStartDetails details,
    BoxConstraints constraints,
  ) {
    if (_pantallaBloqueada || _estaSaliendo) return;
    _temporizadorOcultarOSD?.cancel();
    _controladorAnimacionResetZoom?.stop();

    _escalaBasePellizco = _nivelZoomNotifier.value;
    _offsetBasePellizco = _offsetActual;
    _focalInicial = details.localFocalPoint;
    _ultimoPointerCount = details.pointerCount;
    _distanciaArrastreCarrusel = 0.0;
    _carruselAbiertoEnGesto = false;

    if (details.pointerCount >= 2) {
      _modoGestoActivo = _ModoGestoTactil.zoomYPaneoMultitactil;
      _tipoGestoActual = TipoGestoOSD.zoom;
      _notificarCambioOSD();
    } else {
      if (_nivelZoomNotifier.value > 1.05) {
        _modoGestoActivo = _ModoGestoTactil.panConUnDedo;
      } else {
        _modoGestoActivo = _ModoGestoTactil.indeterminado;
      }
    }
  }

  void _alActualizarEscala(
    ScaleUpdateDetails details,
    BoxConstraints constraints,
  ) {
    if (_pantallaBloqueada || _estaSaliendo) return;

    // Transición dinámica: si se añade un 2do dedo durante un arrastre de 1 dedo
    if (details.pointerCount >= 2 &&
        _modoGestoActivo != _ModoGestoTactil.zoomYPaneoMultitactil) {
      if (_arrastrandoScrubber) {
        _arrastrandoScrubber = false;
      }
      _modoGestoActivo = _ModoGestoTactil.zoomYPaneoMultitactil;
      _escalaBasePellizco = _nivelZoomNotifier.value;
      _offsetBasePellizco = _offsetActual;
      _focalInicial = details.localFocalPoint;
      _ultimoPointerCount = details.pointerCount;
      _tipoGestoActual = TipoGestoOSD.zoom;
      _notificarCambioOSD();
    }

    // Reanclar si cambia la cantidad de dedos durante un gesto multitáctil
    // (incluyendo levantar 1 dedo antes que el otro) para evitar saltos bruscos.
    if (_modoGestoActivo == _ModoGestoTactil.zoomYPaneoMultitactil &&
        details.pointerCount != _ultimoPointerCount) {
      _ultimoPointerCount = details.pointerCount;
      _escalaBasePellizco = _nivelZoomNotifier.value;
      _offsetBasePellizco = _offsetActual;
      _focalInicial = details.localFocalPoint;
    }

    // 1. Zoom multitáctil y paneo libre (2 dedos) con resistencia elástica bajo 1.0x
    if (_modoGestoActivo == _ModoGestoTactil.zoomYPaneoMultitactil) {
      final escalaCruda = details.pointerCount >= 2
          ? (_escalaBasePellizco * details.scale)
          : _escalaBasePellizco;
      final nuevaEscala = LogicaAcopleZoom.aplicarResistenciaElastica(
        escalaCruda,
      );
      final deltaFocal = details.localFocalPoint - _focalInicial;
      final nuevoOffset = _offsetBasePellizco + deltaFocal;
      final tamanoViewport = Size(constraints.maxWidth, constraints.maxHeight);

      final offsetClampeado = nuevaEscala <= 1.0
          ? Offset.zero
          : LogicaAcopleZoom.limitarOffset(
              offset: nuevoOffset,
              escala: nuevaEscala,
              tamanoViewport: tamanoViewport,
            );

      _etiquetaZoomOSD = '';
      _nivelZoomNotifier.value = nuevaEscala;
      _offsetActual = offsetClampeado;
      _matrizTransformacionZoom.value =
          _crearMatrizTransformacion(nuevaEscala, _offsetActual);

      _tipoGestoActual = TipoGestoOSD.zoom;
      _notificarCambioOSD();
      return;
    }

    // 2. Paneo con 1 dedo si el video ya tiene zoom activo (>1.05x)
    if (_modoGestoActivo == _ModoGestoTactil.panConUnDedo) {
      final deltaFocal = details.localFocalPoint - _focalInicial;
      final nuevoOffset = _offsetBasePellizco + deltaFocal;
      final escalaActual = _nivelZoomNotifier.value;
      final offsetClampeado = LogicaAcopleZoom.limitarOffset(
        offset: nuevoOffset,
        escala: escalaActual,
        tamanoViewport: Size(constraints.maxWidth, constraints.maxHeight),
      );

      _offsetActual = offsetClampeado;
      _matrizTransformacionZoom.value =
          _crearMatrizTransformacion(escalaActual, offsetClampeado);
      return;
    }

    // 3. 1 dedo en modo normal (zoom 1.0x) -> Deslizar para minimizar, Brillo, Volumen o Seek
    if (_modoGestoActivo == _ModoGestoTactil.indeterminado) {
      final dx = details.localFocalPoint.dx - _focalInicial.dx;
      final dy = details.localFocalPoint.dy - _focalInicial.dy;

      if (dx.abs() > 10.0 || dy.abs() > 10.0) {
        // Deslizamiento hacia arriba desde la zona inferior para abrir el carrusel "Más videos"
        // (solo cuando la función opcional está activada en Ajustes).
        final esHaciaArriba = dy < -12.0 && dy.abs() > (dx.abs() * 1.1);
        final enZonaInferior = _focalInicial.dy > (constraints.maxHeight * 0.72);
        final enFranjaCentralInferior =
            _focalInicial.dy > (constraints.maxHeight * 0.60) &&
            _focalInicial.dx >= (constraints.maxWidth * 0.22) &&
            _focalInicial.dx <= (constraints.maxWidth * 0.78);

        // Deslizamiento hacia abajo para minimizar estilo YouTube:
        // Se activa con arrastre hacia abajo predominante iniciando en la zona superior o franja central.
        final esHaciaAbajo = dy > 12.0 && dy > (dx.abs() * 1.1);
        final enZonaSuperior = _focalInicial.dy < (constraints.maxHeight * 0.40);
        final enFranjaCentral = _focalInicial.dx >= (constraints.maxWidth * 0.25) &&
            _focalInicial.dx <= (constraints.maxWidth * 0.75);

        if (ServicioPreferencias.carruselMasVideosNotifier.value &&
            !_mostrandoCuentaRegresivaAutoplay &&
            _playlist.isNotEmpty &&
            esHaciaArriba &&
            (enZonaInferior || enFranjaCentralInferior)) {
          _finalizarRafagaSalto();
          _modoGestoActivo = _ModoGestoTactil.abrirCarruselVideos;
          _tipoGestoActual = TipoGestoOSD.ninguno;
          _notificarCambioOSD();
        } else if (esHaciaAbajo && (enZonaSuperior || enFranjaCentral)) {
          _finalizarRafagaSalto();
          _modoGestoActivo = _ModoGestoTactil.minimizarDeslizando;
          _tipoGestoActual = TipoGestoOSD.ninguno;
          _notificarCambioOSD();
        } else if (dy.abs() > dx.abs()) {
          _finalizarRafagaSalto();
          final esLadoIzquierdo =
              _focalInicial.dx < (constraints.maxWidth / 2.0);
          if (esLadoIzquierdo) {
            _modoGestoActivo = _ModoGestoTactil.brillo;
            _tipoGestoActual = TipoGestoOSD.brillo;
          } else {
            _modoGestoActivo = _ModoGestoTactil.volumen;
            _tipoGestoActual = TipoGestoOSD.volumen;
          }
        } else {
          if (_estaInicializado) {
            final posicionBaseMs =
                _acumuladorSalto.obtenerPosicionOptimistaActiva() ??
                _reproductor.state.position.inMilliseconds;
            _modoGestoActivo = _ModoGestoTactil.seek;
            _arrastrandoScrubber = true;
            _cancelarSaltoPendienteYReiniciar();
            _posicionInicialTouchX = details.localFocalPoint.dx;
            _posicionInicialSeekMs = posicionBaseMs;
            _diferenciaSeekSegundos = 0;
            _posicionSeekArrastreMs = _posicionInicialSeekMs;
            _tipoGestoActual = TipoGestoOSD.posicionTiempo;
          }
        }
      } else {
        return;
      }
    }

    if (_modoGestoActivo == _ModoGestoTactil.abrirCarruselVideos) {
      _distanciaArrastreCarrusel =
          (_focalInicial.dy - details.localFocalPoint.dy).clamp(0.0, 220.0);
      if (!_carruselAbiertoEnGesto && _distanciaArrastreCarrusel >= 52.0) {
        _carruselAbiertoEnGesto = true;
        unawaited(HapticFeedback.selectionClick());
        _mostrarCarruselMasVideos();
      }
      return;
    }

    if (_modoGestoActivo == _ModoGestoTactil.minimizarDeslizando) {
      final deltaY = (details.localFocalPoint.dy - _focalInicial.dy)
          .clamp(0.0, constraints.maxHeight);
      _offsetDeslizamientoMinimizar.value = deltaY;
      return;
    }

    if (_modoGestoActivo == _ModoGestoTactil.brillo) {
      final deltaSensibilidad = -details.focalPointDelta.dy / 200.0;
      _valorBrilloActual =
          (_valorBrilloActual + deltaSensibilidad).clamp(-1.0, 1.0);

      if (_valorBrilloActual >= 0.0) {
        _opacidadFiltroNoche.value = 0.0;
        try {
          ScreenBrightness.instance.setApplicationScreenBrightness(
            _valorBrilloActual,
          );
        } catch (_) {}
      } else {
        _opacidadFiltroNoche.value =
            (-_valorBrilloActual * 0.75).clamp(0.0, 0.75);
        try {
          ScreenBrightness.instance.setApplicationScreenBrightness(0.0);
        } catch (_) {}
      }

      _tipoGestoActual = TipoGestoOSD.brillo;
      _notificarCambioOSD();
    } else if (_modoGestoActivo == _ModoGestoTactil.volumen) {
      final deltaSensibilidad = -details.focalPointDelta.dy / 220.0;
      final volumenSistemaPrevio = _volumenSistemaActual;
      final boostPrevio = _boostAudioActual;

      final resultado = LogicaAmplificadorAudio.aplicarDeltaGestoVolumen(
        volumenSistema: _volumenSistemaActual,
        boostActual: _boostAudioActual,
        delta: deltaSensibilidad,
        boostHabilitado: _boostEnGestoHabilitado,
      );

      _volumenSistemaActual = resultado.volumenSistema;
      _boostAudioActual = resultado.boostAudio;
      _valorVolumenActual = resultado.valorOsd;

      final cambioSistema =
          (_volumenSistemaActual - volumenSistemaPrevio).abs() >= 0.002 ||
          (_volumenSistemaActual == 0.0 && volumenSistemaPrevio != 0.0) ||
          (_volumenSistemaActual == 1.0 && volumenSistemaPrevio != 1.0);
      if (cambioSistema) {
        try {
          _controladorVolumen.setVolume(_volumenSistemaActual);
        } catch (_) {}
      }

      final cambioBoost =
          (_boostAudioActual - boostPrevio).abs() >= 0.002 ||
          (_boostAudioActual == LogicaAmplificadorAudio.boostMinimo &&
              boostPrevio != LogicaAmplificadorAudio.boostMinimo) ||
          (_boostAudioActual == LogicaAmplificadorAudio.boostMaximo &&
              boostPrevio != LogicaAmplificadorAudio.boostMaximo);
      if (cambioBoost) {
        unawaited(_aplicarBoostAudioAlMotor(_boostAudioActual));
      }
      if (resultado.entroEnBoost || resultado.alcanzoLimite) {
        unawaited(HapticFeedback.lightImpact());
      }

      _tipoGestoActual = TipoGestoOSD.volumen;
      _notificarCambioOSD();
    } else if (_modoGestoActivo == _ModoGestoTactil.seek) {
      final duracionTotalMs = _reproductor.state.duration.inMilliseconds;
      if (duracionTotalMs <= 0) return;

      final deltaX = details.localFocalPoint.dx - _posicionInicialTouchX;
      final factorSegundos = 120.0 / constraints.maxWidth;
      final segundos = (deltaX * factorSegundos).round();

      _diferenciaSeekSegundos = segundos;
      _posicionSeekArrastreMs = (_posicionInicialSeekMs + (segundos * 1000))
          .clamp(0, duracionTotalMs);

      _tipoGestoActual = TipoGestoOSD.posicionTiempo;
      _osdSeekEsSaltoRapido = false;
      _actualizarProgreso(posicionMs: _posicionSeekArrastreMs);
      _notificarCambioOSD();
      _ejecutarFastSeek(Duration(milliseconds: _posicionSeekArrastreMs));
    }
  }

  Future<void> _alFinalizarEscala(ScaleEndDetails details) async {
    if (_modoGestoActivo == _ModoGestoTactil.abrirCarruselVideos) {
      final velocidadY = details.velocity.pixelsPerSecond.dy;
      if (!_carruselAbiertoEnGesto &&
          (_distanciaArrastreCarrusel > 28.0 || velocidadY < -420.0)) {
        _carruselAbiertoEnGesto = true;
        unawaited(HapticFeedback.selectionClick());
        _mostrarCarruselMasVideos();
      }
      _distanciaArrastreCarrusel = 0.0;
      _carruselAbiertoEnGesto = false;
      _modoGestoActivo = _ModoGestoTactil.ninguno;
      return;
    }

    if (_modoGestoActivo == _ModoGestoTactil.minimizarDeslizando) {
      final desplazamientoY = _offsetDeslizamientoMinimizar.value;
      final velocidadY = details.velocity.pixelsPerSecond.dy;
      if (desplazamientoY > 110.0 || velocidadY > 800.0) {
        final altura = MediaQuery.sizeOf(context).height;
        _animarYCompletarMinimizacion(altura);
      } else {
        _animarCancelacionMinimizacion();
      }
      _modoGestoActivo = _ModoGestoTactil.ninguno;
      _programarOcultarOSD();
      return;
    }

    if (_modoGestoActivo == _ModoGestoTactil.zoomYPaneoMultitactil ||
        _modoGestoActivo == _ModoGestoTactil.panConUnDedo) {
      final fueZoomMultitactil =
          _modoGestoActivo == _ModoGestoTactil.zoomYPaneoMultitactil;
      final escalaRellenar = _calcularEscalaRellenarActual(
        _tamanoViewportActual,
      );
      final resultado = LogicaAcopleZoom.calcularObjetivoAcopleAlSoltar(
        escalaActual: _nivelZoomNotifier.value,
        offsetActual: _offsetActual,
        escalaRellenar: escalaRellenar,
        tamanoViewport: _tamanoViewportActual,
      );

      if (resultado.debeAnimar) {
        final etiqueta = resultado.tipo == TipoAcopleZoom.rellenarPantalla
            ? 'Ajuste a pantalla'
            : '';
        final emitirHaptico =
            resultado.tipo == TipoAcopleZoom.ajusteOriginal ||
            resultado.tipo == TipoAcopleZoom.rellenarPantalla;
        _animarAcopleZoom(
          escalaObjetivo: resultado.escalaObjetivo,
          offsetObjetivo: resultado.offsetObjetivo,
          animado: true,
          etiquetaOsd: etiqueta,
          mostrarOsd: fueZoomMultitactil,
          emitirHaptico: emitirHaptico,
        );
      } else if (resultado.tipo == TipoAcopleZoom.ajusteOriginal) {
        _etiquetaZoomOSD = '';
        _nivelZoomNotifier.value = 1.0;
        _offsetActual = Offset.zero;
        _matrizTransformacionZoom.value = Matrix4.identity();
        if (fueZoomMultitactil) {
          _mostrarOSDZoom(1.0);
        }
      } else if (resultado.tipo == TipoAcopleZoom.rellenarPantalla &&
          fueZoomMultitactil) {
        _etiquetaZoomOSD = 'Ajuste a pantalla';
        _mostrarOSDZoom(resultado.escalaObjetivo);
      }

      _modoGestoActivo = _ModoGestoTactil.ninguno;
      _programarOcultarOSD();
      return;
    }

    if (_modoGestoActivo == _ModoGestoTactil.volumen && mounted) {
      setState(() {});
    }

    if (_modoGestoActivo == _ModoGestoTactil.seek) {
      _arrastrandoScrubber = false;
      _actualizarProgreso(posicionMs: _posicionSeekArrastreMs);
      _despacharSeek(_posicionSeekArrastreMs, exacto: true);
      _programarGuardadoTrasSeek(_posicionSeekArrastreMs);
      _reiniciarTemporizadorOcultarControles();
    }

    _modoGestoActivo = _ModoGestoTactil.ninguno;
    _programarOcultarOSD();
  }

  void _animarYCompletarMinimizacion(double alturaMaxima) {
    _controladorAnimacionMinimizar?.dispose();
    final controlador = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _controladorAnimacionMinimizar = controlador;
    final inicio = _offsetDeslizamientoMinimizar.value;
    final animacion = Tween<double>(begin: inicio, end: alturaMaxima).animate(
      CurvedAnimation(parent: controlador, curve: Curves.easeInCubic),
    );
    animacion.addListener(() {
      _offsetDeslizamientoMinimizar.value = animacion.value;
    });
    controlador.forward().then((_) {
      if (mounted && !_estaSaliendo) {
        _minimizarAPip();
      }
    });
  }

  void _animarCancelacionMinimizacion() {
    _controladorAnimacionMinimizar?.dispose();
    final controlador = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _controladorAnimacionMinimizar = controlador;
    final inicio = _offsetDeslizamientoMinimizar.value;
    final animacion = Tween<double>(begin: inicio, end: 0.0).animate(
      CurvedAnimation(parent: controlador, curve: Curves.easeOutCubic),
    );
    animacion.addListener(() {
      _offsetDeslizamientoMinimizar.value = animacion.value;
    });
    controlador.forward();
  }

  void _mostrarOSDSeek(int seg, int posObjetivoMs) {
    _temporizadorOcultarOSD?.cancel();
    _tipoGestoActual = TipoGestoOSD.posicionTiempo;
    _osdSeekEsSaltoRapido = true;
    _diferenciaSeekSegundos = seg;
    _posicionSeekArrastreMs = posObjetivoMs;
    _notificarCambioOSD();
    _programarOcultarOSD(duracion: _acumuladorSalto.ventanaAcumulacion);
  }

  void _programarOcultarOSD({
    Duration duracion = const Duration(milliseconds: 1200),
  }) {
    _temporizadorOcultarOSD?.cancel();
    _temporizadorOcultarOSD = Timer(duracion, () {
      if (mounted && !_estaSaliendo) {
        _tipoGestoActual = TipoGestoOSD.ninguno;
        _osdSeekEsSaltoRapido = false;
        _notificarCambioOSD();
      }
    });
  }

  void _alHacerDobleToque(TapDownDetails details, BoxConstraints constraints) {
    if (_pantallaBloqueada || _estaSaliendo) return;

    // Si el video tiene zoom activo (> 1.05x), el doble toque restablece el zoom a 1.0x suavemente
    if (_nivelZoomNotifier.value > 1.05) {
      _finalizarRafagaSalto();
      _restablecerZoom(animado: true);
      return;
    }

    final puntoX = details.localPosition.dx;
    final deltaSegundos = puntoX > (constraints.maxWidth / 2) ? 10 : -10;
    _ejecutarSaltoRelativo(deltaSegundos, activarRafagaPantalla: true);
  }

  /// Gestiona un toque simple en el lienzo:
  /// - Si hay una ráfaga de salto rápida activa (tras el doble toque inicial),
  ///   cada toque consecutivo suma/resta 10 s inmediatamente sin alternar el HUD.
  /// - En estado normal, alterna la visibilidad de los controles (o botón de desbloqueo).
  void _alSoltarToquePantalla(TapUpDetails details, BoxConstraints constraints) {
    if (_estaSaliendo) return;

    if (!_pantallaBloqueada &&
        _enRafagaSaltoNotifier.value &&
        _acumuladorSalto.estaActivo()) {
      if (_nivelZoomNotifier.value > 1.05) {
        _finalizarRafagaSalto();
        _restablecerZoom(animado: true);
        return;
      }
      final puntoX = details.localPosition.dx;
      final deltaSegundos = puntoX > (constraints.maxWidth / 2) ? 10 : -10;
      _ejecutarSaltoRelativo(deltaSegundos, activarRafagaPantalla: true);
      return;
    }

    if (_enRafagaSaltoNotifier.value) {
      _finalizarRafagaSalto();
    }
    _alTocarPantalla();
  }

  @override
  void dispose() {
    _idTransicionModoNoche++;
    _temporizadorPausaSegundoPlano?.cancel();
    _subscripcionPipNativo?.cancel();
    _subscripcionCierrePipNativo?.cancel();
    ServicioPreferencias.estilizadoSubtitulosNotifier.removeListener(
      _alCambiarEstilizadoSubtitulosGlobal,
    );
    ServicioPreferencias.modoNocheAudioNotifier.removeListener(
      _alCambiarModoNocheGlobal,
    );
    WidgetsBinding.instance.removeObserver(this);
    _temporizadorOcultarControles?.cancel();
    _temporizadorOcultarOSD?.cancel();
    _temporizadorOcultarBotonDesbloqueo?.cancel();
    _temporizadorSincronizarBarras?.cancel();
    _temporizadorRefrescoPistasModal?.cancel();
    _temporizadorApagadoTimer?.cancel();
    _temporizadorAutoplay?.cancel();
    _temporizadorReintentoPistas?.cancel();
    _temporizadorDespachoSalto?.cancel();
    _temporizadorFinRafagaSalto?.cancel();
    _temporizadorGuardarSeek?.cancel();
    if (_temporizadorGuardarVelocidad?.isActive ?? false) {
      _temporizadorGuardarVelocidad?.cancel();
      unawaited(
        ServicioPreferencias.guardarVelocidadPreferida(_velocidadActual)
            .catchError((_) {}),
      );
    }

    for (final s in _suscripciones) {
      s.cancel();
    }
    _controladorAnimacionResetZoom?.dispose();
    _controladorAnimacionMinimizar?.dispose();
    _offsetDeslizamientoMinimizar.dispose();
    _matrizTransformacionZoom.dispose();
    _nivelZoomNotifier.dispose();
    _alFinalizarPulsacionLarga();
    _velocidadRapida2xActiva.dispose();
    _velocidadRapidaDestino.dispose();
    _enRafagaSaltoNotifier.dispose();
    _mostrarControlesNotifier.dispose();
    _framesPrecargadosAvisoSiguiente = null;
    unawaited(ServicioMiniaturasVideo.cancelarExtraccionFramesAviso());
    _mostrarAvisoSiguienteNotifier.dispose();
    _estadoProgreso.dispose();
    _estadoReproduccion.dispose();
    _segundosRestantesAutoplayNotifier.dispose();
    _versionOSD.dispose();
    _capitulosNotifier.dispose();
    _capituloSaltarNotifier.dispose();
    _estadoPistasNotifier.dispose();
    _opacidadFiltroNoche.dispose();
    _controladorVistaPrevia.dispose();

    try {
      _controladorVolumen.removeListener();
    } catch (_) {}
    try {
      ScreenBrightness.instance.resetApplicationScreenBrightness();
    } catch (_) {}
    WakelockPlus.disable();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.edgeToEdge,
        overlays: SystemUiOverlay.values,
      ),
    );

    // Si el reproductor fue cedido al PiP, se mantiene vivo para el mini-reproductor;
    // en caso contrario se recicla en el pool precalentado para apertura instantánea (<50ms).
    if (_reproductorCreado && !_reproductorCedidoAlPip) {
      unawaited(
        PiscinaReproductor.instancia.reciclarOLiberar(
          reproductor: _reproductor,
          controlador: _controladorVideo,
          huboFallbackSoftware: _reintentadoConSoftware,
        ),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          if (_mostrandoCuentaRegresivaAutoplay) {
            _cancelarCuentaRegresivaAutoplay();
            return;
          }
          if (_pantallaBloqueada) {
            _alternarBloqueo();
            return;
          }
          final esCompletado = _videoActual.estaCompletado ||
              _reproductor.state.completed ||
              _esVideoCompletado(
                _reproductor.state.position.inMilliseconds,
                _reproductor.state.duration.inMilliseconds,
              );
          if (_estaInicializado && !_tieneError && !esCompletado) {
            _minimizarAPip();
          } else {
            _manejarSalida();
          }
        }
      },
      child: _construirCuerpoReproductor(context),
    );
  }

  Widget _construirCuerpoReproductor(BuildContext context) {
    if (_tieneError) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  color: ColoresApp.acentoPrimario,
                  size: 56,
                ),
                const SizedBox(height: 16),
                const Text(
                  'No se pudo reproducir el video',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _mensajeError,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: ColoresApp.textoSecundario,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ColoresApp.acentoPrimario,
                    foregroundColor: ColoresApp.textoSobreAcento,
                  ),
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    color: ColoresApp.textoSobreAcento,
                  ),
                  label: Text(
                    'Regresar',
                    style: TextStyle(color: ColoresApp.textoSobreAcento),
                  ),
                  onPressed: _manejarSalida,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final esHorizontal =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    // Si la aplicación se encuentra en modo Picture-in-Picture nativo del sistema Android,
    // renderizar ÚNICAMENTE el video puro y limpio sin barras de interfaz, controles ni gestos.
    if (ServicioPipNativo.estaEnPip && _reproductorCreado) {
      return ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: _LienzoVideo(
                controlador: _controladorVideo,
                aspecto: ModoRelacionAspecto.ajustar,
              ),
            ),
            CapaSubtitulosEstilizados(
              reproductor: _reproductor,
              estiloListenable: ServicioPreferencias.estiloSubtitulosNotifier,
              estilizadoActivoListenable:
                  ServicioPreferencias.estilizadoSubtitulosNotifier,
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, constraints) {
          _tamanoViewportActual = Size(
            constraints.maxWidth,
            constraints.maxHeight,
          );
          final nuevoHorizontal =
              constraints.maxWidth > constraints.maxHeight;
          if (_estaEnHorizontal != nuevoHorizontal) {
            _estaEnHorizontal = nuevoHorizontal;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _restablecerZoom(animado: false);
            });
          }

          return ValueListenableBuilder<bool>(
            valueListenable: _enRafagaSaltoNotifier,
            builder: (context, enRafagaSalto, child) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) =>
                    _alSoltarToquePantalla(details, constraints),
                onDoubleTapDown: enRafagaSalto
                    ? null
                    : (details) => _ultimoDetalleDobleToque = details,
                onDoubleTap: enRafagaSalto
                    ? null
                    : () {
                        final detalle = _ultimoDetalleDobleToque;
                        _ultimoDetalleDobleToque = null;
                        if (detalle != null) {
                          _alHacerDobleToque(detalle, constraints);
                        }
                      },
                onDoubleTapCancel: enRafagaSalto
                    ? null
                    : () => _ultimoDetalleDobleToque = null,
                onScaleStart: (details) =>
                    _alIniciarEscala(details, constraints),
                onScaleUpdate: (details) =>
                    _alActualizarEscala(details, constraints),
                onScaleEnd: _alFinalizarEscala,
                onLongPressStart: _alIniciarPulsacionLarga,
                onLongPressEnd: (_) => _alFinalizarPulsacionLarga(),
                onLongPressCancel: _alFinalizarPulsacionLarga,
                child: child,
              );
            },
            child: ValueListenableBuilder<double>(
              valueListenable: _offsetDeslizamientoMinimizar,
              builder: (context, offsetY, child) {
                if (offsetY <= 0.0) return child!;
                final progreso =
                    (offsetY / constraints.maxHeight).clamp(0.0, 1.0);
                final escala =
                    (1.0 - (progreso * 0.40)).clamp(0.55, 1.0);
                return Transform.translate(
                  offset: Offset(0, offsetY),
                  child: Transform.scale(
                    scale: escala,
                    alignment: Alignment.topCenter,
                    child: ClipRRect(
                      borderRadius:
                          BorderRadius.circular(progreso * 24.0),
                      child: child,
                    ),
                  ),
                );
              },
              child: Stack(
              fit: StackFit.expand,
              children: [
                // 0. FONDO DIFUMINADO EN TIEMPO REAL (MODO AMBIENTE) PARA BORDES NEGROS
                // Se acopla automáticamente en horizontal (laterales), vertical (arriba/abajo)
                // y al acercar o alejar con el gesto de zoom.
                if (_reproductorCreado)
                  Positioned.fill(
                    child: FondoDifuminadoVideo(
                      controlador: _controladorVideo,
                      configListenable:
                          ServicioPreferencias.configFondoDifuminadoNotifier,
                      nivelZoomListenable: _nivelZoomNotifier,
                      tamanoViewport: _tamanoViewportActual,
                      aspecto: _aspectoActual,
                    ),
                  ),

                // 1. RENDERIZADO DEL VIDEO NATIVO CON MEDIA_KIT (LIBMPV) AISLADO CON TRANSFORM
                // Se monta en cuanto existe `_reproductorCreado` y nunca se desmonta al cambiar
                // de video para evitar desconectar y reconectar el Surface hardware en Android.
                if (_reproductorCreado)
                  ClipRect(
                    child: ValueListenableBuilder<Matrix4>(
                      valueListenable: _matrizTransformacionZoom,
                      builder: (context, matriz, child) {
                        return Transform(
                          transform: matriz,
                          alignment: Alignment.center,
                          child: child,
                        );
                      },
                      child: RepaintBoundary(
                        child: Center(
                          child: _LienzoVideo(
                            controlador: _controladorVideo,
                            aspecto: _aspectoActual,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (!_estaInicializado)
                  Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        ColoresApp.acentoPrimario,
                      ),
                    ),
                  ),

                // 1.2 CAPA DE SUBTÍTULOS ESTILIZADOS EN TIEMPO REAL (144Hz)
                // Se pinta directamente con el estilo activo (color, tamaño, posición,
                // fondo y contorno) y se actualiza al instante sin reconstruir el video.
                if (_reproductorCreado)
                  Positioned.fill(
                    child: SafeArea(
                      child: CapaSubtitulosEstilizados(
                        reproductor: _reproductor,
                        estiloListenable:
                            ServicioPreferencias.estiloSubtitulosNotifier,
                        estilizadoActivoListenable:
                            ServicioPreferencias.estilizadoSubtitulosNotifier,
                      ),
                    ),
                  ),

                // 1.5 FILTRO DE ATENUACIÓN EXTRA / MODO NOCHE (SUB-CERO)
                // Se coloca sobre el video pero por debajo de los controles y OSD,
                // con IgnorePointer para no bloquear toques ni gestos.
                ValueListenableBuilder<double>(
                  valueListenable: _opacidadFiltroNoche,
                  builder: (context, opacidad, _) {
                    if (opacidad <= 0.0) return const SizedBox.shrink();
                    return RepaintBoundary(
                      child: IgnorePointer(
                        child: Container(
                          color: Colors.black.withValues(alpha: opacidad),
                        ),
                      ),
                    );
                  },
                ),

                // 2. El OSD se actualiza sin reconstruir la superficie de video.
                ValueListenableBuilder<int>(
                  valueListenable: _versionOSD,
                  builder: (context, _, child) {
                    return RepaintBoundary(
                      child: IndicadorGestoOSD(
                        tipoGesto: _tipoGestoActual,
                        valor: _tipoGestoActual == TipoGestoOSD.brillo
                            ? _valorBrilloActual
                            : _valorVolumenActual,
                        diferenciaSegundos: _diferenciaSeekSegundos,
                        posicionObjetivoMs: _posicionSeekArrastreMs,
                        duracionTotalMs: _videoActual.duracionTotalMs,
                        esSaltoRapido: _osdSeekEsSaltoRapido,
                        porcentajeZoom: _nivelZoomNotifier.value,
                        etiquetaZoomEspecial: _etiquetaZoomOSD,
                        tituloCapitulo: _tituloCapituloOSD,
                        indiceCapitulo: _indiceCapituloOSD,
                        totalCapitulos: _capitulosNotifier.value.length,
                      ),
                    );
                  },
                ),

                // 3. Controles cinemáticos con FadeTransition GPU que desmonta el HUD
                //    cuando termina de ocultarse (0 capas VRAM mientras miras el video).
                ListenableBuilder(
                  listenable: _visibilidadControlesListenable,
                  builder: (context, child) {
                    final visible =
                        _mostrarControlesNotifier.value &&
                        !_pantallaBloqueada &&
                        !_velocidadRapida2xActiva.value &&
                        _estaInicializado;
                    return _CapaControlesAnimada(
                      visible: visible,
                      child: child!,
                    );
                  },
                  child: ControlesReproductor(
                        tituloVideo: _videoActual.nombreSinExtension,
                        estadoProgreso: _estadoProgreso,
                        estadoReproduccion: _estadoReproduccion,
                        controladorVistaPrevia: _controladorVistaPrevia,
                        pantallaBloqueada: _pantallaBloqueada,
                        velocidadActual: _velocidadActual,
                        boostAudioActual: _boostAudioActual,
                        modoNocheActivo:
                            ServicioPreferencias.modoNocheAudioNotifier.value,
                        aspectoActual: _aspectoActual,
                        esPantallaCompletaHorizontal: esHorizontal,
                        esFavorito: _videoActual.esFavorito,
                        haySiguiente: _indiceActual < _playlist.length - 1,
                        hayAnterior: _indiceActual > 0,
                        cantidadVideosPlaylist: _playlist.length,
                        bucleABActivo:
                            _buclePuntoA != null || _buclePuntoB != null,
                        esZoomActivo: () => _nivelZoomNotifier.value > 1.05,
                        alRestablecerZoom: () =>
                            _restablecerZoom(animado: true),
                        alAlternarPlayPause: _alternarPlayPause,
                        alIniciarCambioProgreso: _iniciarCambioProgreso,
                        alCambiarProgreso: _cambiarProgreso,
                        alFinalizarCambioProgreso: _finalizarCambioProgreso,
                        alRegresar: () {
                          final esCompletado = _videoActual.estaCompletado ||
                              _reproductor.state.completed ||
                              _esVideoCompletado(
                                _reproductor.state.position.inMilliseconds,
                                _reproductor.state.duration.inMilliseconds,
                              );
                          if (_estaInicializado && !_tieneError && !esCompletado) {
                            _minimizarAPip();
                          } else {
                            _manejarSalida();
                          }
                        },
                        alMinimizar: () => (_estaInicializado && !_tieneError)
                            ? _minimizarAPip()
                            : null,
                        alActivarPipNativo: () => ServicioPipNativo.activarPip(),
                        capitulosNotifier: _capitulosNotifier,
                        alMostrarModalCapitulos: _mostrarModalCapitulos,
                        alSiguienteCapitulo: _irASiguienteCapitulo,
                        alAntesDeAbrirOpciones: _ocultarControlesParaPanel,
                        alAlternarBloqueo: _alternarBloqueo,
                        alMostrarModalVelocidad: () {
                          _ocultarControlesParaPanel();
                          unawaited(
                            ModalVelocidad.mostrar(
                              context,
                              velocidadActual: _velocidadActual,
                              alSeleccionarVelocidad: _cambiarVelocidad,
                            ),
                          );
                        },
                        alCambiarVelocidadRapida: _cambiarVelocidad,
                        alMostrarAmplificadorAudio:
                            _mostrarModalAmplificadorAudio,
                        alCambiarBoostRapido: _cambiarBoostAudioManual,
                        alCambiarModoNoche: _cambiarModoNocheAudio,
                        alMostrarModalAspecto: () {
                          _ocultarControlesParaPanel();
                          unawaited(
                            ModalAspecto.mostrar(
                              context,
                              aspectoActual: _aspectoActual,
                              alSeleccionarAspecto: _cambiarAspecto,
                            ),
                          );
                        },
                        alMostrarModalPistas: _mostrarModalPistas,
                        alAlternarOrientacion: _alternarOrientacion,
                        alLiberarOrientacion: _liberarOrientacion,
                        alSaltarAdelante: _saltarAdelante,
                        alSaltarAtras: _saltarAtras,
                        alSiguienteVideo: _indiceActual < _playlist.length - 1
                            ? _reproducirSiguienteVideo
                            : null,
                        alVideoAnterior: _indiceActual > 0
                            ? _reproducirVideoAnterior
                            : null,
                        alCapturarPantalla: _capturarPantalla,
                        alMostrarPlaylist: _alPulsarBotonListaVideos,
                        alMostrarTemporizadorApagado: _mostrarModalTemporizador,
                        alMostrarSincronizacion: _mostrarModalSincronizacion,
                        alAlternarFavorito: _alternarFavorito,
                        alMarcarPuntoA: _marcarPuntoBucleA,
                        alMarcarPuntoB: _marcarPuntoBucleB,
                        alLimpiarBucle: _limpiarBucleAB,
                        alMostrarInfoVideo: _mostrarInformacionVideo,
                      ),
                    ),

                // 3.5 Botón contextual estilo Crunchyroll (Saltar intro / outro / créditos)
                if (_estaInicializado &&
                    !_pantallaBloqueada &&
                    !_mostrandoCuentaRegresivaAutoplay)
                  ValueListenableBuilder<bool>(
                    valueListenable: _mostrarControlesNotifier,
                    builder: (context, controlesVisibles, _) {
                      return BotonSaltarCapitulo(
                        capituloSaltarNotifier: _capituloSaltarNotifier,
                        velocidad2xNotifier: _velocidadRapida2xActiva,
                        controlesVisibles: controlesVisibles,
                        alSaltar: _ejecutarSaltoCapituloEspecial,
                      );
                    },
                  ),

                // 3.6 Mini aviso flotante "A continuación" con frames aleatorios del siguiente video
                if (_estaInicializado &&
                    !_pantallaBloqueada &&
                    !_mostrandoCuentaRegresivaAutoplay &&
                    _indiceActual < _playlist.length - 1)
                  ValueListenableBuilder<bool>(
                    valueListenable: _mostrarAvisoSiguienteNotifier,
                    builder: (context, mostrarAviso, _) {
                      if (!mostrarAviso) return const SizedBox.shrink();
                      final siguiente = _playlist[_indiceActual + 1];
                      return ValueListenableBuilder<ConfigAvisoSiguienteVideo>(
                        valueListenable:
                            ServicioPreferencias.configAvisoSiguienteNotifier,
                        builder: (context, configAviso, _) {
                          if (!configAviso.activo) {
                            return const SizedBox.shrink();
                          }
                          return ValueListenableBuilder<bool>(
                            valueListenable: _mostrarControlesNotifier,
                            builder: (context, controlesVisibles, _) {
                              return AvisoSiguienteVideo(
                                key: ValueKey(
                                  'aviso_${_videoActual.ruta}_${siguiente.ruta}',
                                ),
                                siguienteVideo: siguiente,
                                configuracion: configAviso,
                                controlesVisibles: controlesVisibles,
                                esHorizontal: esHorizontal,
                                framesPrecargados:
                                    _framesPrecargadosAvisoSiguiente,
                                alReproducirSiguiente: () {
                                  _mostrarAvisoSiguienteNotifier.value = false;
                                  _framesPrecargadosAvisoSiguiente = null;
                                  _reproducirSiguienteVideo();
                                },
                                alCerrar: () {
                                  _mostrarAvisoSiguienteNotifier.value = false;
                                  _framesPrecargadosAvisoSiguiente = null;
                                },
                                alFinalizarCiclo: () {
                                  _mostrarAvisoSiguienteNotifier.value = false;
                                  _framesPrecargadosAvisoSiguiente = null;
                                },
                              );
                            },
                          );
                        },
                      );
                    },
                  ),

                // 4. Pastilla flotante de velocidad 2x rápida estilo YouTube (aislada con ValueListenableBuilder)
                PastillaVelocidad2x(
                  velocidad2xNotifier: _velocidadRapida2xActiva,
                  velocidadDestinoNotifier: _velocidadRapidaDestino,
                ),

                // 4. Botón de desbloqueo flotante (cuando SÍ está bloqueado)
                if (_pantallaBloqueada) _construirBotonDesbloqueoFlotante(),

                // 5. Superposición de cuenta regresiva estilo YouTube (Autoplay aislada)
                if (_mostrandoCuentaRegresivaAutoplay &&
                    _siguienteVideoAutoplay != null &&
                    !_pantallaBloqueada)
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: ValueListenableBuilder<int>(
                        valueListenable: _segundosRestantesAutoplayNotifier,
                        builder: (context, segundos, _) {
                          return OverlayReproduccionAutomatica(
                            siguienteVideo: _siguienteVideoAutoplay!,
                            segundosRestantes: segundos,
                            totalSegundos: 5,
                            reproduccionAutomaticaActiva:
                                _reproduccionAutomatica,
                            alReproducirAhora: _reproducirAhoraAutoplay,
                            alCancelar: _cancelarCuentaRegresivaAutoplay,
                            alAlternarAutoPlay: _alternarReproduccionAutomatica,
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
            ),
          );
        },
    ),
  );
  }

  /// Botón de desbloqueo ergonómico en la zona inferior izquierda (alineado con la posición del candado).
  Widget _construirBotonDesbloqueoFlotante() {
    final insets = MediaQuery.paddingOf(context);
    return Positioned(
      bottom: 18 + insets.bottom,
      left: 18 + insets.left,
      child: AnimatedOpacity(
        opacity: _mostrarBotonDesbloqueo ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        child: IgnorePointer(
          ignoring: !_mostrarBotonDesbloqueo,
          child: SuperficieGlass(
            borderRadius: BorderRadius.circular(24),
            esBotonReproductor: true,
            colorBorde: ColoresApp.acentoAmbar.withValues(alpha: 0.8),
            grosorBorde: 1.4,
            multiplicadorTinte: 1.15,
            colorRespaldo: Colors.black.withValues(alpha: 0.75),
            bordeRespaldo: Border.all(
              color: ColoresApp.acentoAmbar.withValues(alpha: 0.8),
              width: 1.4,
            ),
            sombras: const [
              BoxShadow(
                color: Colors.black54,
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _alternarBloqueo,
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_rounded,
                        color: ColoresApp.acentoAmbar,
                        size: 18,
                      ),
                      const SizedBox(width: 7),
                      const Text(
                        'Desbloquear',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Widget dedicado y aislado para el renderizado del video nativo.
/// Permite mantener estable la instancia de Video y evitar reconstrucciones
/// innecesarias del renderizador cuando cambian otros estados en la pantalla.
class _LienzoVideo extends StatelessWidget {
  final VideoController controlador;
  final ModoRelacionAspecto aspecto;

  const _LienzoVideo({required this.controlador, required this.aspecto});

  @override
  Widget build(BuildContext context) {
    BoxFit fit = BoxFit.contain;

    switch (aspecto) {
      case ModoRelacionAspecto.ajustar:
        fit = BoxFit.contain;
        break;
      case ModoRelacionAspecto.rellenar:
        fit = BoxFit.cover;
        break;
      case ModoRelacionAspecto.dieciseisNueve:
        return AspectRatio(
          aspectRatio: 16 / 9,
          child: Video(
            controller: controlador,
            fit: BoxFit.fill,
            fill: Colors.transparent,
            controls: NoVideoControls,
            subtitleViewConfiguration: const SubtitleViewConfiguration(
              visible: false,
            ),
          ),
        );
      case ModoRelacionAspecto.cuatroTres:
        return AspectRatio(
          aspectRatio: 4 / 3,
          child: Video(
            controller: controlador,
            fit: BoxFit.fill,
            fill: Colors.transparent,
            controls: NoVideoControls,
            subtitleViewConfiguration: const SubtitleViewConfiguration(
              visible: false,
            ),
          ),
        );
      case ModoRelacionAspecto.original:
        fit = BoxFit.none;
        break;
    }

    return Video(
      controller: controlador,
      fit: fit,
      fill: Colors.transparent,
      controls: NoVideoControls,
      subtitleViewConfiguration: const SubtitleViewConfiguration(
        visible: false,
      ),
    );
  }
}

/// Pastilla flotante OSD para velocidad rápida 2x temporal (al mantener pulsado estilo YouTube).
/// Aislada en su propio RepaintBoundary y ValueListenableBuilder para evitar reconstrucciones.
class PastillaVelocidad2x extends StatelessWidget {
  final ValueNotifier<bool> velocidad2xNotifier;
  final ValueNotifier<double> velocidadDestinoNotifier;

  const PastillaVelocidad2x({
    super.key,
    required this.velocidad2xNotifier,
    required this.velocidadDestinoNotifier,
  });

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);

    return Positioned(
      top: 24 + insets.top,
      left: 0,
      right: 0,
      child: RepaintBoundary(
        child: Center(
          child: ValueListenableBuilder<bool>(
            valueListenable: velocidad2xNotifier,
            builder: (context, activa, _) {
              return AnimatedOpacity(
                opacity: activa ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeInOut,
                child: IgnorePointer(
                  ignoring: !activa,
                  child: ValueListenableBuilder<double>(
                    valueListenable: velocidadDestinoNotifier,
                    builder: (context, velocidad, _) {
                      final etiqueta =
                          '${velocidad.toStringAsFixed(velocidad % 1 == 0 ? 0 : 1)}x';
                      return SuperficieGlass(
                        borderRadius: BorderRadius.circular(20),
                        esBotonReproductor: true,
                        aislarRepintado: false,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        colorBorde: ColoresApp.acentoPrimario.withValues(
                          alpha: 0.70,
                        ),
                        grosorBorde: 1.2,
                        multiplicadorTinte: 1.15,
                        colorRespaldo: Colors.black.withValues(alpha: 0.75),
                        bordeRespaldo: Border.all(
                          color: ColoresApp.acentoPrimario.withValues(
                            alpha: 0.70,
                          ),
                          width: 1.2,
                        ),
                        sombras: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              etiqueta,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Icon(
                              Icons.fast_forward_rounded,
                              color: ColoresApp.acentoPrimario,
                              size: 16,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Capa animada dedicada para el HUD del reproductor:
/// - Usa `FadeTransition` puro en GPU (110 ms entrada / 130 ms salida) respetando
///   `MediaQuery.disableAnimationsOf`.
/// - Desmonta completamente los controles (`SizedBox.shrink()`) cuando la
///   animación de salida termina, liberando memoria de capas GPU y evitando
///   suscripciones activas mientras se reproduce el video en pantalla limpia.
class _CapaControlesAnimada extends StatefulWidget {
  final bool visible;
  final Widget child;

  const _CapaControlesAnimada({required this.visible, required this.child});

  @override
  State<_CapaControlesAnimada> createState() => _CapaControlesAnimadaState();
}

class _CapaControlesAnimadaState extends State<_CapaControlesAnimada>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controlador;
  late final CurvedAnimation _opacidad;
  bool _inicializado = false;

  @override
  void initState() {
    super.initState();
    _controlador = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 110),
      reverseDuration: const Duration(milliseconds: 130),
    )..addStatusListener(_alCambiarEstado);
    _opacidad = CurvedAnimation(
      parent: _controlador,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_inicializado) {
      _inicializado = true;
      _controlador.value = widget.visible ? 1.0 : 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant _CapaControlesAnimada oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible == widget.visible) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controlador.value = widget.visible ? 1.0 : 0.0;
      setState(() {});
      return;
    }
    if (widget.visible) {
      if (_controlador.isDismissed) {
        setState(() {});
      }
      unawaited(_controlador.forward());
    } else {
      unawaited(_controlador.reverse());
    }
  }

  void _alCambiarEstado(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controlador.removeStatusListener(_alCambiarEstado);
    _opacidad.dispose();
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible && _controlador.isDismissed) {
      return const SizedBox.shrink();
    }
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _opacidad,
        child: IgnorePointer(ignoring: !widget.visible, child: widget.child),
      ),
    );
  }
}
