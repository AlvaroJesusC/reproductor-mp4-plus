import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../constantes/colores_app.dart';
import '../../modelos/modelo_capitulo_video.dart';
import '../../modelos/modelo_config_glassmorphism.dart';
import '../../modelos/modelo_opciones_reproduccion.dart';
import '../../modelos/modelo_video.dart';
import '../../servicios/servicio_preferencias.dart';
import '../../servicios/servicio_sistema_hud.dart';
import '../superficie_glass.dart';
import 'panel_lateral_opciones.dart';
import 'vista_previa_scrubber.dart';

/// Controles cinemáticos, minimalistas y completos con diseño OLED y micro-aislamiento reactivo.
class ControlesReproductor extends StatelessWidget {
  final String tituloVideo;
  final ValueNotifier<EstadoProgresoReproductor> estadoProgreso;
  final ValueNotifier<EstadoReproduccionVideo> estadoReproduccion;
  final ControladorVistaPreviaScrubber? controladorVistaPrevia;
  final bool pantallaBloqueada;
  final double velocidadActual;
  final double boostAudioActual;
  final bool modoNocheActivo;
  final ModoRelacionAspecto aspectoActual;
  final bool esPantallaCompletaHorizontal;
  final bool esFavorito;
  final bool haySiguiente;
  final bool hayAnterior;
  final int cantidadVideosPlaylist;
  final bool bucleABActivo;

  // Callbacks de interacción
  final VoidCallback alAlternarPlayPause;
  final ValueChanged<double>? alIniciarCambioProgreso;
  final ValueChanged<double> alCambiarProgreso;
  final ValueChanged<double> alFinalizarCambioProgreso;
  final VoidCallback alRegresar;
  final VoidCallback alAlternarBloqueo;
  final VoidCallback alMostrarModalVelocidad;
  final ValueChanged<double>? alCambiarVelocidadRapida;
  final VoidCallback? alMostrarAmplificadorAudio;
  final ValueChanged<double>? alCambiarBoostRapido;
  final ValueChanged<bool>? alCambiarModoNoche;
  final VoidCallback alMostrarModalAspecto;
  final VoidCallback alMostrarModalPistas;
  final VoidCallback alAlternarOrientacion;
  final VoidCallback? alLiberarOrientacion;
  final VoidCallback alSaltarAdelante;
  final VoidCallback alSaltarAtras;
  final VoidCallback? alSiguienteVideo;
  final VoidCallback? alVideoAnterior;
  final VoidCallback? alCapturarPantalla;
  final VoidCallback? alMostrarPlaylist;
  final VoidCallback? alMostrarTemporizadorApagado;
  final VoidCallback? alMostrarSincronizacion;
  final VoidCallback? alAlternarFavorito;
  final VoidCallback? alMarcarPuntoA;
  final VoidCallback? alMarcarPuntoB;
  final VoidCallback? alLimpiarBucle;
  final VoidCallback? alMostrarInfoVideo;
  final ValueGetter<bool>? esZoomActivo;
  final VoidCallback? alRestablecerZoom;
  final VoidCallback? alMinimizar;
  final VoidCallback? alActivarPipNativo;
  final ValueNotifier<List<CapituloVideo>>? capitulosNotifier;
  final VoidCallback? alMostrarModalCapitulos;
  final VoidCallback? alSiguienteCapitulo;
  final VoidCallback? alAntesDeAbrirOpciones;

  const ControlesReproductor({
    super.key,
    required this.tituloVideo,
    required this.estadoProgreso,
    required this.estadoReproduccion,
    this.controladorVistaPrevia,
    required this.pantallaBloqueada,
    required this.velocidadActual,
    this.boostAudioActual = 1.0,
    this.modoNocheActivo = false,
    required this.aspectoActual,
    required this.esPantallaCompletaHorizontal,
    this.esFavorito = false,
    this.haySiguiente = false,
    this.hayAnterior = false,
    this.cantidadVideosPlaylist = 1,
    this.bucleABActivo = false,
    this.esZoomActivo,
    this.alRestablecerZoom,
    this.alMinimizar,
    this.alActivarPipNativo,
    this.capitulosNotifier,
    this.alMostrarModalCapitulos,
    this.alSiguienteCapitulo,
    this.alAntesDeAbrirOpciones,
    required this.alAlternarPlayPause,
    this.alIniciarCambioProgreso,
    required this.alCambiarProgreso,
    required this.alFinalizarCambioProgreso,
    required this.alRegresar,
    required this.alAlternarBloqueo,
    required this.alMostrarModalVelocidad,
    this.alCambiarVelocidadRapida,
    this.alMostrarAmplificadorAudio,
    this.alCambiarBoostRapido,
    this.alCambiarModoNoche,
    required this.alMostrarModalAspecto,
    required this.alMostrarModalPistas,
    required this.alAlternarOrientacion,
    this.alLiberarOrientacion,
    required this.alSaltarAdelante,
    required this.alSaltarAtras,
    this.alSiguienteVideo,
    this.alVideoAnterior,
    this.alCapturarPantalla,
    this.alMostrarPlaylist,
    this.alMostrarTemporizadorApagado,
    this.alMostrarSincronizacion,
    this.alAlternarFavorito,
    this.alMarcarPuntoA,
    this.alMarcarPuntoB,
    this.alLimpiarBucle,
    this.alMostrarInfoVideo,
  });

  static const BoxDecoration _degradadoEstandar = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xB3000000),
        Colors.transparent,
        Colors.transparent,
        Color(0xCC000000),
      ],
      stops: [0.0, 0.25, 0.65, 1.0],
    ),
  );

  static const BoxDecoration _degradadoMinimalista = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0x78000000),
        Colors.transparent,
        Colors.transparent,
        Color(0x99000000),
      ],
      stops: [0.0, 0.20, 0.74, 1.0],
    ),
  );

  bool get _hayEstadoEspecialActivo =>
      (velocidadActual - 1.0).abs() > 0.02 ||
      boostAudioActual > 1.005 ||
      modoNocheActivo ||
      bucleABActivo ||
      (esZoomActivo?.call() ?? false);

  void _abrirPanelOpciones(BuildContext context) {
    alAntesDeAbrirOpciones?.call();
    final capitulos = capitulosNotifier?.value ?? const [];
    final idxCap = CapituloVideo.indiceEnPosicion(
      capitulos,
      estadoProgreso.value.posicionMs,
    );
    final tieneSiguienteCap =
        capitulos.isNotEmpty && (idxCap + 1) < capitulos.length;

    unawaited(
      PanelLateralOpciones.mostrar(
        context,
        velocidadActual: velocidadActual,
        boostAudioActual: boostAudioActual,
        modoNocheActivo: modoNocheActivo,
        esPantallaCompletaHorizontal: esPantallaCompletaHorizontal,
        zoomActivo: esZoomActivo?.call() ?? false,
        alRestablecerZoom: alRestablecerZoom,
        alActivarPipNativo: alActivarPipNativo,
        alMostrarModalVelocidad: alMostrarModalVelocidad,
        alCambiarVelocidadRapida: alCambiarVelocidadRapida,
        alMostrarAmplificadorAudio: alMostrarAmplificadorAudio,
        alCambiarBoostRapido: alCambiarBoostRapido,
        alCambiarModoNoche: alCambiarModoNoche,
        alMostrarSincronizacion: alMostrarSincronizacion,
        alMostrarInfoVideo: alMostrarInfoVideo,
        alAlternarOrientacion: alAlternarOrientacion,
        alLiberarOrientacion: alLiberarOrientacion,
        cantidadCapitulos: capitulos.length,
        alMostrarModalCapitulos: alMostrarModalCapitulos,
        alSiguienteCapitulo: tieneSiguienteCap ? alSiguienteCapitulo : null,
        esFavorito: esFavorito,
        cantidadVideosPlaylist: cantidadVideosPlaylist,
        hayAnterior: hayAnterior,
        haySiguiente: haySiguiente,
        alMostrarModalPistas: alMostrarModalPistas,
        alMostrarPlaylist: alMostrarPlaylist,
        alAlternarBloqueo: alAlternarBloqueo,
        alMostrarModalAspecto: alMostrarModalAspecto,
        alAlternarFavorito: alAlternarFavorito,
        alCapturarPantalla: alCapturarPantalla,
        alMostrarTemporizadorApagado: alMostrarTemporizadorApagado,
        alMinimizar: alMinimizar,
        alVideoAnterior: alVideoAnterior,
        alSiguienteVideo: alSiguienteVideo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ConfigGlassmorphism>(
      valueListenable: ServicioPreferencias.configGlassmorphismNotifier,
      builder: (context, configGlass, _) {
        return ValueListenableBuilder<EstiloControlesReproductor>(
          valueListenable:
              ServicioPreferencias.estiloControlesReproductorNotifier,
          builder: (context, estilo, _) {
            if (estilo.esMinimalista) {
              return _construirHudMinimalista(context, estilo, configGlass);
            }
            return DecoratedBox(
              decoration: _degradadoEstandar,
              child: SafeArea(
                maintainBottomViewPadding: true,
                child: Column(
                  children: [
                    // 1. BARRA SUPERIOR (Regresar, Título, Hora/Batería, Favorito, Screenshot, Sleep Timer)
                    RepaintBoundary(
                      child: _construirBarraSuperior(context, configGlass),
                    ),

                    // 1.5 INSIGNIAS DE ESTADO ACTIVO (Velocidad, Boost, Modo Noche, Bucle A-B, Zoom)
                    RepaintBoundary(
                      child: _construirBadgesEstadoHud(configGlass),
                    ),

                    // 2. CONTROLES CENTRALES DESTACADOS (Anterior, -10s, Play/Pause 60px, +10s, Siguiente)
                    Expanded(
                      child: RepaintBoundary(
                        child: _construirControlesCentrales(configGlass),
                      ),
                    ),

                    // 3. PANEL DE CONTROLES INFERIORES (TIMELINE + BOTONERA LIMPIA)
                    RepaintBoundary(
                      child: _construirPanelInferior(context, configGlass),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// HUD minimalista (ultra-limpio o con riel lateral translúcido).
  /// Mantiene aislados los RepaintBoundary para cero impacto a 144 Hz.
  Widget _construirHudMinimalista(
    BuildContext context,
    EstiloControlesReproductor estilo,
    ConfigGlassmorphism configGlass,
  ) {
    final usaRielLateral = estilo.usaRielLateral;
    final tieneEstadoEspecial = _hayEstadoEspecialActivo;

    return DecoratedBox(
      decoration: _degradadoMinimalista,
      child: SafeArea(
        maintainBottomViewPadding: true,
        child: Column(
          children: [
            // 1. BARRA SUPERIOR MÍNIMA (Regresar + Título + [••• solo sin riel lateral])
            RepaintBoundary(
              child: _BarraSuperiorMinimalista(
                tituloVideo: tituloVideo,
                configGlass: configGlass,
                alRegresar: alRegresar,
                mostrarBotonOpciones: !usaRielLateral,
                tieneEstadoEspecial: tieneEstadoEspecial,
                alAbrirOpciones: () => _abrirPanelOpciones(context),
              ),
            ),

            // 2. CENTRO DESPEJADO (Solo Play/Pausa + riel lateral opcional en el borde derecho)
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: RepaintBoundary(
                      child: _BotonPlayPauseAislado(
                        estadoReproduccion: estadoReproduccion,
                        configGlass: configGlass,
                        alAlternarPlayPause: alAlternarPlayPause,
                        tamano: 54,
                        estiloMinimalista: true,
                      ),
                    ),
                  ),
                  if (usaRielLateral)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 10),
                        child: RepaintBoundary(
                          child: _RielLateralMinimalista(
                            configGlass: configGlass,
                            esPantallaCompletaHorizontal:
                                esPantallaCompletaHorizontal,
                            tieneEstadoEspecial: tieneEstadoEspecial,
                            alMostrarModalPistas: alMostrarModalPistas,
                            alAlternarBloqueo: alAlternarBloqueo,
                            alAlternarOrientacion: alAlternarOrientacion,
                            alAbrirOpciones: () => _abrirPanelOpciones(context),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // 3. LÍNEA DE TIEMPO FINA DE UNA SOLA FILA (sin botonera inferior)
            RepaintBoundary(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 12, 8),
                child: _BarraProgresoAislada(
                  estadoProgreso: estadoProgreso,
                  configGlass: configGlass,
                  capitulosNotifier: capitulosNotifier,
                  controladorVistaPrevia: controladorVistaPrevia,
                  esHorizontal: esPantallaCompletaHorizontal,
                  modoCompacto: true,
                  alMostrarModalCapitulos: alMostrarModalCapitulos,
                  alIniciarCambioProgreso: alIniciarCambioProgreso,
                  alCambiarProgreso: alCambiarProgreso,
                  alFinalizarCambioProgreso: alFinalizarCambioProgreso,
                  accionFinal: usaRielLateral
                      ? null
                      : _BotonCircularGlass(
                          icono: esPantallaCompletaHorizontal
                              ? Icons.fullscreen_exit_rounded
                              : Icons.fullscreen_rounded,
                          tooltip: esPantallaCompletaHorizontal
                              ? 'Modo vertical'
                              : 'Pantalla completa',
                          configGlass: configGlass,
                          tamano: 36,
                          tamanoIcono: 21,
                          alPresionar: alAlternarOrientacion,
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Barra superior con botones rápidos y título del video.
  Widget _construirBarraSuperior(
    BuildContext context,
    ConfigGlassmorphism configGlass,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          SuperficieGlass(
            configOverride: configGlass,
            borderRadius: BorderRadius.circular(10),
            esBotonReproductor: true,
            multiplicadorTinte: 0.92,
            colorRespaldo: Colors.black.withValues(alpha: 0.5),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: alRegresar,
                borderRadius: BorderRadius.circular(10),
                child: const Padding(
                  padding: EdgeInsets.all(7),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
          if (alMinimizar != null) ...[
            const SizedBox(width: 8),
            SuperficieGlass(
              configOverride: configGlass,
              borderRadius: BorderRadius.circular(10),
              esBotonReproductor: true,
              multiplicadorTinte: 0.92,
              colorRespaldo: Colors.black.withValues(alpha: 0.5),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: alMinimizar,
                  borderRadius: BorderRadius.circular(10),
                  child: const Padding(
                    padding: EdgeInsets.all(7),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(width: 12),

          // Título del video
          Expanded(
            child: Text(
              tituloVideo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.2,
                shadows: [
                  Shadow(
                    color: Colors.black87,
                    offset: Offset(0, 1),
                    blurRadius: 3,
                  ),
                ],
              ),
            ),
          ),

          // Indicador discreto de hora y batería en pantalla completa horizontal
          if (esPantallaCompletaHorizontal)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: _IndicadorHoraBateriaHud(configGlass: configGlass),
            ),

          // Acciones rápidas agrupadas en cápsula de cristal (Favorito, Captura HD, Sleep Timer)
          if (alAlternarFavorito != null ||
              alCapturarPantalla != null ||
              alMostrarTemporizadorApagado != null)
            SuperficieGlass(
              configOverride: configGlass,
              borderRadius: BorderRadius.circular(18),
              esBotonReproductor: true,
              aislarRepintado: false,
              multiplicadorTinte: 0.88,
              grosorBorde: 0.85,
              colorRespaldo: Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (alAlternarFavorito != null)
                    IconButton(
                      icon: Icon(
                        esFavorito
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: esFavorito
                            ? const Color(0xFFFFD700)
                            : Colors.white.withValues(alpha: 0.88),
                        size: 21,
                      ),
                      tooltip: esFavorito
                          ? 'Quitar de favoritos'
                          : 'Añadir a favoritos',
                      padding: const EdgeInsets.all(6),
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      onPressed: alAlternarFavorito,
                    ),
                  if (alCapturarPantalla != null)
                    IconButton(
                      icon: Icon(
                        Icons.camera_alt_outlined,
                        color: Colors.white.withValues(alpha: 0.88),
                        size: 20,
                      ),
                      tooltip: 'Capturar fotograma HD',
                      padding: const EdgeInsets.all(6),
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      onPressed: alCapturarPantalla,
                    ),
                  if (alMostrarTemporizadorApagado != null)
                    IconButton(
                      icon: Icon(
                        Icons.bedtime_outlined,
                        color: Colors.white.withValues(alpha: 0.88),
                        size: 20,
                      ),
                      tooltip: 'Temporizador de apagado',
                      padding: const EdgeInsets.all(6),
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      onPressed: alMostrarTemporizadorApagado,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _construirBadgesEstadoHud(ConfigGlassmorphism configGlass) {
    return ValueListenableBuilder<bool>(
      valueListenable: ServicioPreferencias.badgesEstadoHudNotifier,
      builder: (context, badgesActivos, _) {
        if (!badgesActivos) return const SizedBox.shrink();

        final badges = <Widget>[];
        if ((velocidadActual - 1.0).abs() > 0.02) {
          badges.add(
            _InsigniaEstadoHud(
              icono: Icons.speed_rounded,
              etiqueta: '${velocidadActual}x',
              color: ColoresApp.acentoPrimario,
              configGlass: configGlass,
              alPresionar: alMostrarModalVelocidad,
            ),
          );
        }
        if (boostAudioActual > 1.005) {
          badges.add(
            _InsigniaEstadoHud(
              icono: Icons.graphic_eq_rounded,
              etiqueta:
                  'Boost ${(boostAudioActual * 100).round().clamp(100, 200)}%',
              color: ColoresApp.acentoBoost,
              configGlass: configGlass,
              alPresionar: alMostrarAmplificadorAudio,
            ),
          );
        }
        if (modoNocheActivo) {
          badges.add(
            _InsigniaEstadoHud(
              icono: Icons.nightlight_round,
              etiqueta: 'Noche',
              color: ColoresApp.acentoAzul,
              configGlass: configGlass,
              alPresionar: alMostrarAmplificadorAudio ??
                  (alCambiarModoNoche != null
                      ? () => alCambiarModoNoche!(false)
                      : null),
            ),
          );
        }
        if (bucleABActivo) {
          badges.add(
            _InsigniaEstadoHud(
              icono: Icons.repeat_rounded,
              etiqueta: 'A-B',
              color: ColoresApp.acentoAmbar,
              configGlass: configGlass,
              alPresionar: alLimpiarBucle,
            ),
          );
        }
        if (esZoomActivo?.call() == true) {
          badges.add(
            _InsigniaEstadoHud(
              icono: Icons.zoom_in_rounded,
              etiqueta: 'Zoom',
              color: ColoresApp.acentoVerde,
              configGlass: configGlass,
              alPresionar: alRestablecerZoom,
            ),
          );
        }

        if (badges.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 14, 4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: badges,
            ),
          ),
        );
      },
    );
  }

  /// Hub central de reproducción con Play/Pausa grande y saltos de 10s y videos.
  Widget _construirControlesCentrales(ConfigGlassmorphism configGlass) {
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Video anterior
          if (alVideoAnterior != null) ...[
            _BotonCircularGlass(
              icono: Icons.skip_previous_rounded,
              tooltip: 'Video anterior',
              configGlass: configGlass,
              tamano: 42,
              tamanoIcono: 26,
              habilitado: hayAnterior,
              alPresionar: hayAnterior ? alVideoAnterior : null,
            ),
            const SizedBox(width: 8),
          ],

          // -10 segundos
          _BotonCircularGlass(
            icono: Icons.replay_10_rounded,
            tooltip: 'Retroceder 10s',
            configGlass: configGlass,
            tamano: 46,
            tamanoIcono: 28,
            alPresionar: alSaltarAtras,
          ),
          const SizedBox(width: 12),

          // Play / Pause central destacado
          _BotonPlayPauseAislado(
            estadoReproduccion: estadoReproduccion,
            configGlass: configGlass,
            alAlternarPlayPause: alAlternarPlayPause,
            tamano: 60,
          ),
          const SizedBox(width: 12),

          // +10 segundos
          _BotonCircularGlass(
            icono: Icons.forward_10_rounded,
            tooltip: 'Adelantar 10s',
            configGlass: configGlass,
            tamano: 46,
            tamanoIcono: 28,
            alPresionar: alSaltarAdelante,
          ),

          // Siguiente video
          if (alSiguienteVideo != null) ...[
            const SizedBox(width: 8),
            _BotonCircularGlass(
              icono: Icons.skip_next_rounded,
              tooltip: 'Siguiente video',
              configGlass: configGlass,
              tamano: 42,
              tamanoIcono: 26,
              habilitado: haySiguiente,
              alPresionar: haySiguiente ? alSiguienteVideo : null,
            ),
          ],
        ],
      ),
    );
  }

  /// Panel inferior completo con barra de tiempo y todos los controles agrupados abajo.
  Widget _construirPanelInferior(
    BuildContext context,
    ConfigGlassmorphism configGlass,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // FILA 1: TIEMPOS Y BARRA DE PROGRESO (Aislado reactivamente)
          _BarraProgresoAislada(
            estadoProgreso: estadoProgreso,
            configGlass: configGlass,
            capitulosNotifier: capitulosNotifier,
            controladorVistaPrevia: controladorVistaPrevia,
            esHorizontal: esPantallaCompletaHorizontal,
            alMostrarModalCapitulos: alMostrarModalCapitulos,
            alIniciarCambioProgreso: alIniciarCambioProgreso,
            alCambiarProgreso: alCambiarProgreso,
            alFinalizarCambioProgreso: alFinalizarCambioProgreso,
          ),

          const SizedBox(height: 4),

          // FILA 2: BOTONERA DE CONTROLES INFERIORES LIMPIA
          _construirFilaBotonera(context, configGlass),
        ],
      ),
    );
  }

  Widget _construirFilaBotonera(
    BuildContext context,
    ConfigGlassmorphism configGlass,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // LADO IZQUIERDO: Cápsula Glass con Subtítulos, Playlist y Bloqueo
        SuperficieGlass(
          configOverride: configGlass,
          borderRadius: BorderRadius.circular(22),
          esBotonReproductor: true,
          aislarRepintado: false,
          recortarContenido: false,
          multiplicadorTinte: 0.90,
          grosorBorde: 0.85,
          colorRespaldo: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(
                  Icons.subtitles_outlined,
                  color: Colors.white,
                  size: 21,
                ),
                tooltip: 'Subtítulos / Audio',
                padding: const EdgeInsets.all(7),
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                onPressed: alMostrarModalPistas,
              ),
              if (alMostrarPlaylist != null) ...[
                const SizedBox(width: 2),
                IconButton(
                  icon: Badge(
                    isLabelVisible: cantidadVideosPlaylist > 1,
                    label: Text('$cantidadVideosPlaylist'),
                    backgroundColor: ColoresApp.acentoPrimario,
                    child: const Icon(
                      Icons.playlist_play_rounded,
                      color: Colors.white,
                      size: 23,
                    ),
                  ),
                  tooltip: 'Lista de videos / Episodios',
                  padding: const EdgeInsets.all(7),
                  constraints: const BoxConstraints(
                    minWidth: 38,
                    minHeight: 38,
                  ),
                  onPressed: alMostrarPlaylist,
                ),
              ],
              const SizedBox(width: 2),
              IconButton(
                icon: const Icon(
                  Icons.lock_outline_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                tooltip: 'Bloquear pantalla',
                padding: const EdgeInsets.all(7),
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                onPressed: alAlternarBloqueo,
              ),
            ],
          ),
        ),

        // LADO DERECHO: Cápsula Glass con Aspecto, Pantalla Completa y Más Opciones (•••)
        SuperficieGlass(
          configOverride: configGlass,
          borderRadius: BorderRadius.circular(22),
          esBotonReproductor: true,
          aislarRepintado: false,
          recortarContenido: false,
          multiplicadorTinte: 0.90,
          grosorBorde: 0.85,
          colorRespaldo: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(
                  Icons.aspect_ratio_rounded,
                  color: Colors.white,
                  size: 21,
                ),
                tooltip: 'Ajuste de pantalla',
                padding: const EdgeInsets.all(7),
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                onPressed: alMostrarModalAspecto,
              ),
              const SizedBox(width: 2),
              IconButton(
                icon: Icon(
                  esPantallaCompletaHorizontal
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded,
                  color: Colors.white,
                  size: 24,
                ),
                tooltip: esPantallaCompletaHorizontal
                    ? 'Modo vertical'
                    : 'Pantalla completa',
                padding: const EdgeInsets.all(7),
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                onPressed: alAlternarOrientacion,
              ),
              const SizedBox(width: 2),
              IconButton(
                icon: const Icon(
                  Icons.more_horiz_rounded,
                  color: Colors.white,
                  size: 23,
                ),
                padding: const EdgeInsets.all(7),
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                tooltip: 'Más opciones',
                onPressed: () => _abrirPanelOpciones(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Widget aislado para la barra de progreso y etiquetas de tiempo.
/// Al estar aislado con su propio ValueListenableBuilder y RepaintBoundary, el avance continuo del tiempo
/// redibuja únicamente este componente, dejando estáticos todos los botones y degradados.
class _BarraProgresoAislada extends StatelessWidget {
  static SliderThemeData get _temaSliderEstandar => SliderThemeData(
    trackHeight: 3.5,
    activeTrackColor: ColoresApp.barraProgreso,
    secondaryActiveTrackColor: const Color(0x66FFFFFF),
    inactiveTrackColor: const Color(0x33FFFFFF),
    thumbColor: ColoresApp.barraProgreso,
    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
    overlayColor: ColoresApp.acentoPrimario.withValues(alpha: 0.22),
    overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
  );

  static SliderThemeData get _temaSliderCompacto => SliderThemeData(
    trackHeight: 2.6,
    activeTrackColor: ColoresApp.barraProgreso,
    secondaryActiveTrackColor: const Color(0x55FFFFFF),
    inactiveTrackColor: const Color(0x2EFFFFFF),
    thumbColor: ColoresApp.barraProgreso,
    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5),
    overlayColor: ColoresApp.acentoPrimario.withValues(alpha: 0.20),
    overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
  );

  final ValueNotifier<EstadoProgresoReproductor> estadoProgreso;
  final ConfigGlassmorphism configGlass;
  final ValueNotifier<List<CapituloVideo>>? capitulosNotifier;
  final ControladorVistaPreviaScrubber? controladorVistaPrevia;
  final bool esHorizontal;
  final bool modoCompacto;
  final Widget? accionFinal;
  final VoidCallback? alMostrarModalCapitulos;
  final ValueChanged<double>? alIniciarCambioProgreso;
  final ValueChanged<double> alCambiarProgreso;
  final ValueChanged<double> alFinalizarCambioProgreso;

  const _BarraProgresoAislada({
    required this.estadoProgreso,
    required this.configGlass,
    this.capitulosNotifier,
    this.controladorVistaPrevia,
    this.esHorizontal = false,
    this.modoCompacto = false,
    this.accionFinal,
    this.alMostrarModalCapitulos,
    this.alIniciarCambioProgreso,
    required this.alCambiarProgreso,
    required this.alFinalizarCambioProgreso,
  });

  @override
  Widget build(BuildContext context) {
    final separacion = modoCompacto ? 6.0 : 8.0;
    final tamanoFuente = modoCompacto ? 12.0 : 13.0;
    final sliderTheme = modoCompacto ? _temaSliderCompacto : _temaSliderEstandar;

    return RepaintBoundary(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!modoCompacto && capitulosNotifier != null)
            ValueListenableBuilder<EstadoProgresoReproductor>(
              valueListenable: estadoProgreso,
              builder: (context, estado, _) {
                return _PastillaCapituloActual(
                  capitulosNotifier: capitulosNotifier!,
                  posicionMs: estado.posicionMs,
                  configGlass: configGlass,
                  alPresionar: alMostrarModalCapitulos,
                );
              },
            ),
          Row(
            children: [
              // Tiempo transcurrido aislado
              ValueListenableBuilder<EstadoProgresoReproductor>(
                valueListenable: estadoProgreso,
                builder: (context, estado, _) {
                  return Text(
                    ModeloVideo.formatearTiempo(estado.posicionMs),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: tamanoFuente,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  );
                },
              ),
              SizedBox(width: separacion),

              // Barra de progreso (Slider): LayoutBuilder, Listener y Burbuja quedan FUERA
              // del ValueListenableBuilder para no reconstruirse en cada tick ni al arrastrar a 144 Hz.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.centerLeft,
                      children: [
                        Listener(
                          behavior: HitTestBehavior.translucent,
                          onPointerDown: (evento) {
                            controladorVistaPrevia?.registrarInicioPunteroY(
                              evento.position.dy,
                            );
                          },
                          onPointerMove: (evento) {
                            controladorVistaPrevia?.alMoverPuntero(
                              evento.position.dy,
                            );
                          },
                          onPointerCancel: (_) {
                            controladorVistaPrevia?.cancelarArrastreSiActivo();
                          },
                          child: SliderTheme(
                            data: sliderTheme,
                            child: ValueListenableBuilder<EstadoProgresoReproductor>(
                              valueListenable: estadoProgreso,
                              builder: (context, estado, _) {
                                final duracionTotalMs = estado.duracionMs;
                                final ratioBuffer = duracionTotalMs > 0
                                    ? (estado.bufferMs / duracionTotalMs).clamp(
                                        0.0,
                                        1.0,
                                      )
                                    : 0.0;
                                final valorProgreso = duracionTotalMs > 0
                                    ? (estado.posicionMs / duracionTotalMs)
                                          .clamp(0.0, 1.0)
                                    : 0.0;
                                return Slider(
                                  value: valorProgreso,
                                  secondaryTrackValue: ratioBuffer,
                                  min: 0.0,
                                  max: 1.0,
                                  onChangeStart: alIniciarCambioProgreso,
                                  onChanged: alCambiarProgreso,
                                  onChangeEnd: alFinalizarCambioProgreso,
                                );
                              },
                            ),
                          ),
                        ),
                        if (capitulosNotifier != null)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: ValueListenableBuilder<List<CapituloVideo>>(
                                valueListenable: capitulosNotifier!,
                                builder: (context, capitulos, _) {
                                  if (capitulos.length <= 1) {
                                    return const SizedBox.shrink();
                                  }
                                  return ValueListenableBuilder<
                                    EstadoProgresoReproductor
                                  >(
                                    valueListenable: estadoProgreso,
                                    builder: (context, estado, _) {
                                      if (estado.duracionMs <= 0) {
                                        return const SizedBox.shrink();
                                      }
                                      return CustomPaint(
                                        painter: _PintorMarcadoresCapitulos(
                                          capitulos: capitulos,
                                          duracionTotalMs: estado.duracionMs,
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                          ),
                        if (controladorVistaPrevia != null)
                          BurbujaVistaPreviaScrubber(
                            controlador: controladorVistaPrevia!,
                            anchoPista: constraints.maxWidth,
                            esHorizontal: esHorizontal,
                          ),
                      ],
                    );
                  },
                ),
              ),
              SizedBox(width: separacion),

              // Tiempo restante o duración total aislado
              ValueListenableBuilder<bool>(
                valueListenable:
                    ServicioPreferencias.mostrarTiempoRestanteNotifier,
                builder: (context, mostrarRestante, _) {
                  return ValueListenableBuilder<EstadoProgresoReproductor>(
                    valueListenable: estadoProgreso,
                    builder: (context, estado, _) {
                      final duracionTotalMs = estado.duracionMs;
                      final restanteMs =
                          (duracionTotalMs - estado.posicionMs).clamp(
                            0,
                            duracionTotalMs,
                          );
                      final textoTiempo = duracionTotalMs > 0
                          ? (mostrarRestante
                                ? '- ${ModeloVideo.formatearTiempo(restanteMs)}'
                                : ModeloVideo.formatearTiempo(duracionTotalMs))
                          : '00:00';
                      return Semantics(
                        button: true,
                        label: mostrarRestante
                            ? 'Tiempo restante $textoTiempo, toca para ver duración total'
                            : 'Duración total $textoTiempo, toca para ver tiempo restante',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () {
                            unawaited(HapticFeedback.selectionClick());
                            unawaited(
                              ServicioPreferencias.guardarMostrarTiempoRestante(
                                !mostrarRestante,
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            child: Text(
                              textoTiempo,
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: tamanoFuente,
                                fontWeight: FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
              if (accionFinal != null) ...[
                const SizedBox(width: 2),
                accionFinal!,
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _PastillaCapituloActual extends StatelessWidget {
  final ValueNotifier<List<CapituloVideo>> capitulosNotifier;
  final int posicionMs;
  final ConfigGlassmorphism configGlass;
  final VoidCallback? alPresionar;

  const _PastillaCapituloActual({
    required this.capitulosNotifier,
    required this.posicionMs,
    required this.configGlass,
    this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ServicioPreferencias.mostrarCapituloEnBarraNotifier,
      builder: (context, mostrar, _) {
        if (!mostrar) return const SizedBox.shrink();
        return ValueListenableBuilder<List<CapituloVideo>>(
          valueListenable: capitulosNotifier,
          builder: (context, capitulos, _) {
            if (capitulos.isEmpty) return const SizedBox.shrink();
            final idx = CapituloVideo.indiceEnPosicion(capitulos, posicionMs);
            if (idx < 0 || idx >= capitulos.length) {
              return const SizedBox.shrink();
            }
            final cap = capitulos[idx];
            return Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Semantics(
                button: alPresionar != null,
                label: 'Capítulo actual: ${cap.titulo}',
                child: SuperficieGlass(
                  configOverride: configGlass,
                  borderRadius: BorderRadius.circular(8),
                  esBotonReproductor: true,
                  aislarRepintado: false,
                  multiplicadorTinte: 0.90,
                  grosorBorde: 0.75,
                  colorRespaldo: Colors.black.withValues(alpha: 0.45),
                  bordeRespaldo: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                    width: 0.7,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: alPresionar,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.bookmarks_rounded,
                              color: ColoresApp.acentoPrimario,
                              size: 12,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                '${idx + 1}. ${cap.titulo}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (alPresionar != null) ...[
                              const SizedBox(width: 2),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: Colors.white60,
                                size: 14,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _InsigniaEstadoHud extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final Color color;
  final ConfigGlassmorphism configGlass;
  final VoidCallback? alPresionar;

  const _InsigniaEstadoHud({
    required this.icono,
    required this.etiqueta,
    required this.color,
    required this.configGlass,
    this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: alPresionar != null,
      label: etiqueta,
      child: SuperficieGlass(
        configOverride: configGlass,
        borderRadius: BorderRadius.circular(10),
        esBotonReproductor: true,
        aislarRepintado: false,
        multiplicadorTinte: 1.0,
        colorBorde: color.withValues(alpha: 0.60),
        grosorBorde: 0.9,
        colorRespaldo: Colors.black.withValues(alpha: 0.56),
        bordeRespaldo: Border.all(
          color: color.withValues(alpha: 0.60),
          width: 0.9,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: alPresionar,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icono, color: color, size: 12.5),
                  const SizedBox(width: 4),
                  Text(
                    etiqueta,
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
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

/// Muestra la hora actual y el porcentaje de batería en pantalla completa inmersiva.
/// Se actualiza solo cada 30 segundos y únicamente cuando el ajuste está activado.
class _IndicadorHoraBateriaHud extends StatefulWidget {
  final ConfigGlassmorphism configGlass;

  const _IndicadorHoraBateriaHud({required this.configGlass});

  @override
  State<_IndicadorHoraBateriaHud> createState() =>
      _IndicadorHoraBateriaHudState();
}

class _IndicadorHoraBateriaHudState extends State<_IndicadorHoraBateriaHud> {
  Timer? _timer;
  DateTime _ahora = DateTime.now();
  EstadoBateriaDispositivo _bateria = EstadoBateriaDispositivo.desconocido;

  @override
  void initState() {
    super.initState();
    ServicioPreferencias.horaYBateriaHudNotifier.addListener(_alCambiarAjuste);
    if (ServicioPreferencias.horaYBateriaHudNotifier.value) {
      _iniciarActualizacion();
    }
  }

  @override
  void dispose() {
    ServicioPreferencias.horaYBateriaHudNotifier.removeListener(
      _alCambiarAjuste,
    );
    _timer?.cancel();
    super.dispose();
  }

  void _alCambiarAjuste() {
    if (!mounted) return;
    if (ServicioPreferencias.horaYBateriaHudNotifier.value) {
      _iniciarActualizacion();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _iniciarActualizacion() {
    _timer?.cancel();
    unawaited(_refrescar());
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      unawaited(_refrescar());
    });
  }

  Future<void> _refrescar() async {
    final nuevaBateria = await ServicioSistemaHud.obtenerEstadoBateria();
    if (!mounted) return;
    setState(() {
      _ahora = DateTime.now();
      _bateria = nuevaBateria;
    });
  }

  IconData _iconoBateria(EstadoBateriaDispositivo bateria) {
    if (bateria.cargando) return Icons.battery_charging_full_rounded;
    final pct = bateria.porcentaje ?? 100;
    if (pct <= 15) return Icons.battery_alert_rounded;
    if (pct <= 35) return Icons.battery_2_bar_rounded;
    if (pct <= 65) return Icons.battery_4_bar_rounded;
    if (pct <= 85) return Icons.battery_6_bar_rounded;
    return Icons.battery_full_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ServicioPreferencias.horaYBateriaHudNotifier,
      builder: (context, activo, _) {
        if (!activo) return const SizedBox.shrink();
        final hora =
            '${_ahora.hour.toString().padLeft(2, '0')}:${_ahora.minute.toString().padLeft(2, '0')}';
        final bateriaBaja =
            _bateria.disponible &&
            !_bateria.cargando &&
            (_bateria.porcentaje ?? 100) <= 15;

        return SuperficieGlass(
          configOverride: widget.configGlass,
          borderRadius: BorderRadius.circular(8),
          esBotonReproductor: true,
          aislarRepintado: false,
          multiplicadorTinte: 0.90,
          grosorBorde: 0.75,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          colorRespaldo: Colors.black.withValues(alpha: 0.45),
          bordeRespaldo: Border.all(
            color: Colors.white.withValues(alpha: 0.12),
            width: 0.7,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                hora,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              if (_bateria.disponible) ...[
                const SizedBox(width: 6),
                Icon(
                  _iconoBateria(_bateria),
                  size: 13.5,
                  color: bateriaBaja
                      ? ColoresApp.acentoPrimario
                      : (_bateria.cargando
                            ? ColoresApp.acentoVerde
                            : Colors.white70),
                ),
                const SizedBox(width: 2),
                Text(
                  '${_bateria.porcentaje}%',
                  style: TextStyle(
                    color: bateriaBaja
                        ? ColoresApp.acentoPrimario
                        : Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Dibuja divisiones verticales sutiles sobre la pista del Slider en cada inicio de capítulo.
class _PintorMarcadoresCapitulos extends CustomPainter {
  static const double _paddingPista = 14.0;
  final List<CapituloVideo> capitulos;
  final int duracionTotalMs;

  static final Paint _pinturaMarca = Paint()
    ..color = Colors.white.withValues(alpha: 0.85)
    ..strokeWidth = 1.8
    ..strokeCap = StrokeCap.round;

  static final Paint _pinturaSombra = Paint()
    ..color = Colors.black.withValues(alpha: 0.65)
    ..strokeWidth = 3.2
    ..strokeCap = StrokeCap.round;

  _PintorMarcadoresCapitulos({
    required this.capitulos,
    required this.duracionTotalMs,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (duracionTotalMs <= 0 || capitulos.length <= 1) return;
    final anchoUtil = size.width - (_paddingPista * 2);
    if (anchoUtil <= 0) return;

    final centroY = size.height / 2;
    final topY = centroY - 4.5;
    final bottomY = centroY + 4.5;

    for (final cap in capitulos) {
      if (cap.inicioMs <= 0 || cap.inicioMs >= duracionTotalMs) continue;
      final ratio = (cap.inicioMs / duracionTotalMs).clamp(0.0, 1.0);
      final x = _paddingPista + (ratio * anchoUtil);
      canvas.drawLine(Offset(x, topY), Offset(x, bottomY), _pinturaSombra);
      canvas.drawLine(Offset(x, topY), Offset(x, bottomY), _pinturaMarca);
    }
  }

  @override
  bool shouldRepaint(covariant _PintorMarcadoresCapitulos oldDelegate) {
    return oldDelegate.duracionTotalMs != duracionTotalMs ||
        !listEquals(oldDelegate.capitulos, capitulos);
  }
}

/// Widget aislado para el botón de Play/Pause y carga de buffer.
/// Solo se redibuja cuando cambia el estado de reproducción o buffering.
class _BotonPlayPauseAislado extends StatelessWidget {
  final ValueNotifier<EstadoReproduccionVideo> estadoReproduccion;
  final ConfigGlassmorphism configGlass;
  final VoidCallback alAlternarPlayPause;
  final double tamano;
  final bool estiloMinimalista;

  const _BotonPlayPauseAislado({
    required this.estadoReproduccion,
    required this.configGlass,
    required this.alAlternarPlayPause,
    this.tamano = 58.0,
    this.estiloMinimalista = false,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<EstadoReproduccionVideo>(
      valueListenable: estadoReproduccion,
      builder: (context, estado, _) {
        if (estado.cargando) {
          return SizedBox(
            width: tamano,
            height: tamano,
            child: CircularProgressIndicator(
              strokeWidth: 3.0,
              valueColor: AlwaysStoppedAnimation<Color>(
                ColoresApp.acentoPrimario,
              ),
            ),
          );
        }

        return Semantics(
          button: true,
          label: estado.reproduciendo ? 'Pausar' : 'Reproducir',
          child: SuperficieGlass(
            configOverride: configGlass,
            esCircular: true,
            esBotonReproductor: true,
            aislarRepintado: false,
            multiplicadorTinte: estiloMinimalista ? 0.72 : 0.90,
            colorBorde: Colors.white.withValues(
              alpha: estiloMinimalista ? 0.70 : 0.88,
            ),
            grosorBorde: estiloMinimalista ? 1.5 : 2.0,
            colorRespaldo: Colors.black.withValues(
              alpha: estiloMinimalista ? 0.30 : 0.40,
            ),
            bordeRespaldo: Border.all(
              color: estiloMinimalista
                  ? Colors.white.withValues(alpha: 0.85)
                  : Colors.white,
              width: estiloMinimalista ? 1.6 : 2.2,
            ),
            sombras: const [
              BoxShadow(
                color: Color(0x55000000),
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: alAlternarPlayPause,
                customBorder: const CircleBorder(),
                child: SizedBox(
                  width: tamano,
                  height: tamano,
                  child: Icon(
                    estado.reproduciendo
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: tamano * 0.58,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Barra superior ultra-limpia del modo minimalista: únicamente regresar, título y
/// opcionalmente un botón de opciones cuando no se usa riel lateral.
class _BarraSuperiorMinimalista extends StatelessWidget {
  final String tituloVideo;
  final ConfigGlassmorphism configGlass;
  final VoidCallback alRegresar;
  final bool mostrarBotonOpciones;
  final bool tieneEstadoEspecial;
  final VoidCallback alAbrirOpciones;

  const _BarraSuperiorMinimalista({
    required this.tituloVideo,
    required this.configGlass,
    required this.alRegresar,
    required this.mostrarBotonOpciones,
    required this.tieneEstadoEspecial,
    required this.alAbrirOpciones,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 12, 4),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Regresar',
            child: SuperficieGlass(
              configOverride: configGlass,
              esCircular: true,
              esBotonReproductor: true,
              multiplicadorTinte: 0.82,
              grosorBorde: 0.85,
              colorRespaldo: Colors.black.withValues(alpha: 0.36),
              bordeRespaldo: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 0.8,
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: alRegresar,
                  customBorder: const CircleBorder(),
                  child: const SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tituloVideo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.15,
                shadows: [
                  Shadow(
                    color: Colors.black87,
                    offset: Offset(0, 1),
                    blurRadius: 3,
                  ),
                ],
              ),
            ),
          ),
          if (mostrarBotonOpciones) ...[
            const SizedBox(width: 8),
            _BotonRielLateral(
              icono: Icons.more_horiz_rounded,
              tooltip: 'Más opciones',
              configGlass: configGlass,
              mostrarIndicadorActivo: tieneEstadoEspecial,
              conFondoCircular: true,
              alPresionar: alAbrirOpciones,
            ),
          ],
        ],
      ),
    );
  }
}

/// Cápsula vertical translúcida acoplada al lateral derecho en el modo
/// "Minimalista lateral". Usa DecoratedBox puro (sin BackdropFilter) para 144 Hz constantes.
class _RielLateralMinimalista extends StatelessWidget {
  final ConfigGlassmorphism configGlass;
  final bool esPantallaCompletaHorizontal;
  final bool tieneEstadoEspecial;
  final VoidCallback alMostrarModalPistas;
  final VoidCallback alAlternarBloqueo;
  final VoidCallback alAlternarOrientacion;
  final VoidCallback alAbrirOpciones;

  const _RielLateralMinimalista({
    required this.configGlass,
    required this.esPantallaCompletaHorizontal,
    required this.tieneEstadoEspecial,
    required this.alMostrarModalPistas,
    required this.alAlternarBloqueo,
    required this.alAlternarOrientacion,
    required this.alAbrirOpciones,
  });

  @override
  Widget build(BuildContext context) {
    return SuperficieGlass(
      configOverride: configGlass,
      borderRadius: BorderRadius.circular(22),
      esBotonReproductor: true,
      aislarRepintado: false,
      multiplicadorTinte: 0.90,
      grosorBorde: 0.85,
      colorRespaldo: Colors.black.withValues(alpha: 0.44),
      bordeRespaldo: Border.all(
        color: Colors.white.withValues(alpha: 0.14),
        width: 0.85,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _BotonRielLateral(
                icono: Icons.subtitles_outlined,
                tooltip: 'Subtítulos / Audio',
                configGlass: configGlass,
                alPresionar: alMostrarModalPistas,
              ),
              const SizedBox(height: 2),
              _BotonRielLateral(
                icono: Icons.lock_outline_rounded,
                tooltip: 'Bloquear pantalla',
                configGlass: configGlass,
                alPresionar: alAlternarBloqueo,
              ),
              const SizedBox(height: 2),
              _BotonRielLateral(
                icono: esPantallaCompletaHorizontal
                    ? Icons.fullscreen_exit_rounded
                    : Icons.fullscreen_rounded,
                tooltip: esPantallaCompletaHorizontal
                    ? 'Modo vertical'
                    : 'Pantalla completa',
                configGlass: configGlass,
                alPresionar: alAlternarOrientacion,
              ),
              const SizedBox(height: 2),
              _BotonRielLateral(
                icono: Icons.more_horiz_rounded,
                tooltip: 'Más opciones',
                configGlass: configGlass,
                mostrarIndicadorActivo: tieneEstadoEspecial,
                alPresionar: alAbrirOpciones,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BotonRielLateral extends StatelessWidget {
  final IconData icono;
  final String tooltip;
  final ConfigGlassmorphism configGlass;
  final bool mostrarIndicadorActivo;
  final bool conFondoCircular;
  final VoidCallback alPresionar;

  const _BotonRielLateral({
    required this.icono,
    required this.tooltip,
    required this.configGlass,
    this.mostrarIndicadorActivo = false,
    this.conFondoCircular = false,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    final contenido = SizedBox(
      width: 38,
      height: 38,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(icono, color: Colors.white, size: 20),
          if (mostrarIndicadorActivo)
            Positioned(
              top: 7,
              right: 7,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ColoresApp.acentoPrimario,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox(width: 6, height: 6),
              ),
            ),
        ],
      ),
    );

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: conFondoCircular
            ? SuperficieGlass(
                configOverride: configGlass,
                esCircular: true,
                esBotonReproductor: true,
                multiplicadorTinte: 0.82,
                grosorBorde: 0.85,
                colorRespaldo: Colors.black.withValues(alpha: 0.36),
                bordeRespaldo: Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                  width: 0.8,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: alPresionar,
                    customBorder: const CircleBorder(),
                    child: contenido,
                  ),
                ),
              )
            : Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: alPresionar,
                  borderRadius: BorderRadius.circular(19),
                  child: contenido,
                ),
              ),
      ),
    );
  }
}

/// Botón circular ligero con Glassmorphism opcional para los controles del reproductor.
class _BotonCircularGlass extends StatelessWidget {
  final IconData icono;
  final String tooltip;
  final ConfigGlassmorphism configGlass;
  final double tamano;
  final double tamanoIcono;
  final bool habilitado;
  final VoidCallback? alPresionar;

  const _BotonCircularGlass({
    required this.icono,
    required this.tooltip,
    required this.configGlass,
    this.tamano = 44,
    this.tamanoIcono = 26,
    this.habilitado = true,
    this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    final colorIcono = habilitado ? Colors.white : Colors.white24;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: habilitado,
        label: tooltip,
        child: SuperficieGlass(
          configOverride: configGlass,
          esCircular: true,
          esBotonReproductor: true,
          aislarRepintado: false,
          multiplicadorTinte: habilitado ? 0.78 : 0.45,
          grosorBorde: 0.85,
          colorBorde: habilitado ? null : Colors.white.withValues(alpha: 0.08),
          colorRespaldo: Colors.transparent,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: habilitado ? alPresionar : null,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: tamano,
                height: tamano,
                child: Icon(icono, color: colorIcono, size: tamanoIcono),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
