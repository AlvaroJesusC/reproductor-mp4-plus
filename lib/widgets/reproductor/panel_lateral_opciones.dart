import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constantes/colores_app.dart';
import '../../modelos/modelo_opciones_reproduccion.dart';
import '../../servicios/servicio_preferencias.dart';
import 'panel_acoplado_reproductor.dart';

/// Panel adaptativo de ajustes y opciones ultraligero a 60/120/144 FPS sin BackdropFilter.
///
/// - En horizontal: se acopla al lateral derecho (`256–310 px`) con arrastre hacia la derecha para cerrar.
/// - En vertical: se acopla como hoja compacta inferior para dejar despejado el video.
/// - En modos minimalistas (`minimalista` / `minimalistaLateral`): organiza los controles en
///   dos pestañas limpias (`Rápido` y `Más`) sin recuadros anidados ni saturación visual.
class PanelLateralOpciones extends StatefulWidget {
  final double velocidadActual;
  final double boostAudioActual;
  final bool modoNocheActivo;
  final bool esPantallaCompletaHorizontal;
  final bool zoomActivo;
  final VoidCallback? alRestablecerZoom;
  final VoidCallback? alActivarPipNativo;
  final VoidCallback alMostrarModalVelocidad;
  final ValueChanged<double>? alCambiarVelocidadRapida;
  final VoidCallback? alMostrarAmplificadorAudio;
  final ValueChanged<double>? alCambiarBoostRapido;
  final ValueChanged<bool>? alCambiarModoNoche;
  final VoidCallback? alMostrarSincronizacion;
  final VoidCallback? alMostrarInfoVideo;
  final VoidCallback alAlternarOrientacion;
  final VoidCallback? alLiberarOrientacion;
  final int cantidadCapitulos;
  final VoidCallback? alMostrarModalCapitulos;
  final VoidCallback? alSiguienteCapitulo;
  final bool esFavorito;
  final int cantidadVideosPlaylist;
  final bool hayAnterior;
  final bool haySiguiente;
  final VoidCallback? alMostrarModalPistas;
  final VoidCallback? alMostrarPlaylist;
  final VoidCallback? alAlternarBloqueo;
  final VoidCallback? alMostrarModalAspecto;
  final VoidCallback? alAlternarFavorito;
  final VoidCallback? alCapturarPantalla;
  final VoidCallback? alMostrarTemporizadorApagado;
  final VoidCallback? alMinimizar;
  final VoidCallback? alVideoAnterior;
  final VoidCallback? alSiguienteVideo;

  const PanelLateralOpciones({
    super.key,
    required this.velocidadActual,
    this.boostAudioActual = 1.0,
    this.modoNocheActivo = false,
    required this.esPantallaCompletaHorizontal,
    this.zoomActivo = false,
    this.alRestablecerZoom,
    this.alActivarPipNativo,
    required this.alMostrarModalVelocidad,
    this.alCambiarVelocidadRapida,
    this.alMostrarAmplificadorAudio,
    this.alCambiarBoostRapido,
    this.alCambiarModoNoche,
    this.alMostrarSincronizacion,
    this.alMostrarInfoVideo,
    required this.alAlternarOrientacion,
    this.alLiberarOrientacion,
    this.cantidadCapitulos = 0,
    this.alMostrarModalCapitulos,
    this.alSiguienteCapitulo,
    this.esFavorito = false,
    this.cantidadVideosPlaylist = 1,
    this.hayAnterior = false,
    this.haySiguiente = false,
    this.alMostrarModalPistas,
    this.alMostrarPlaylist,
    this.alAlternarBloqueo,
    this.alMostrarModalAspecto,
    this.alAlternarFavorito,
    this.alCapturarPantalla,
    this.alMostrarTemporizadorApagado,
    this.alMinimizar,
    this.alVideoAnterior,
    this.alSiguienteVideo,
  });

  /// Despliega el panel acoplado al borde derecho (horizontal) o inferior (vertical).
  static Future<void> mostrar(
    BuildContext context, {
    required double velocidadActual,
    double boostAudioActual = 1.0,
    bool modoNocheActivo = false,
    required bool esPantallaCompletaHorizontal,
    bool zoomActivo = false,
    VoidCallback? alRestablecerZoom,
    VoidCallback? alActivarPipNativo,
    required VoidCallback alMostrarModalVelocidad,
    ValueChanged<double>? alCambiarVelocidadRapida,
    VoidCallback? alMostrarAmplificadorAudio,
    ValueChanged<double>? alCambiarBoostRapido,
    ValueChanged<bool>? alCambiarModoNoche,
    VoidCallback? alMostrarSincronizacion,
    VoidCallback? alMostrarInfoVideo,
    required VoidCallback alAlternarOrientacion,
    VoidCallback? alLiberarOrientacion,
    int cantidadCapitulos = 0,
    VoidCallback? alMostrarModalCapitulos,
    VoidCallback? alSiguienteCapitulo,
    bool esFavorito = false,
    int cantidadVideosPlaylist = 1,
    bool hayAnterior = false,
    bool haySiguiente = false,
    VoidCallback? alMostrarModalPistas,
    VoidCallback? alMostrarPlaylist,
    VoidCallback? alAlternarBloqueo,
    VoidCallback? alMostrarModalAspecto,
    VoidCallback? alAlternarFavorito,
    VoidCallback? alCapturarPantalla,
    VoidCallback? alMostrarTemporizadorApagado,
    VoidCallback? alMinimizar,
    VoidCallback? alVideoAnterior,
    VoidCallback? alSiguienteVideo,
  }) {
    return PanelAcopladoReproductor.mostrar<void>(
      context,
      barrierLabel: 'Cerrar opciones',
      // Barrera transparente para que el video siga viéndose al 100%
      barrierColor: Colors.transparent,
      builder: (_) => PanelLateralOpciones(
        velocidadActual: velocidadActual,
        boostAudioActual: boostAudioActual,
        modoNocheActivo: modoNocheActivo,
        esPantallaCompletaHorizontal: esPantallaCompletaHorizontal,
        zoomActivo: zoomActivo,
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
        cantidadCapitulos: cantidadCapitulos,
        alMostrarModalCapitulos: alMostrarModalCapitulos,
        alSiguienteCapitulo: alSiguienteCapitulo,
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
  State<PanelLateralOpciones> createState() => _PanelLateralOpcionesState();
}

class _PanelLateralOpcionesState extends State<PanelLateralOpciones> {
  static const _divisorFino = Divider(
    height: 10,
    thickness: 0.7,
    indent: 8,
    endIndent: 8,
    color: Color(0x16FFFFFF),
  );

  /// Pestaña activa en modos minimalistas: `0 = Rápido`, `1 = Más`.
  int _indicePestana = 0;

  @override
  Widget build(BuildContext context) {
    final esHorizontal = PanelAcopladoReproductor.esHorizontal(context);

    return PanelAcopladoReproductor(
      factorAnchoHorizontal: 0.40,
      minAnchoHorizontal: 256.0,
      maxAnchoHorizontal: 310.0,
      factorAltoVertical: 0.60,
      minAltoVertical: 260.0,
      maxAltoVertical: 460.0,
      child: ValueListenableBuilder<EstiloControlesReproductor>(
        valueListenable:
            ServicioPreferencias.estiloControlesReproductorNotifier,
        builder: (context, estiloHud, _) {
          final esMinimalista = estiloHud.esMinimalista;
          final contenidoLista = _construirContenidoLista(
            context,
            estiloHud: estiloHud,
            shrinkWrap: !esHorizontal,
          );

          return Column(
            mainAxisSize: esHorizontal ? MainAxisSize.max : MainAxisSize.min,
            children: [
              const EncabezadoPanelAcoplado(
                icono: Icons.tune_rounded,
                titulo: 'Ajustes',
              ),
              if (esMinimalista)
                _SelectorPestanasPanel(
                  indiceActivo: _indicePestana,
                  alSeleccionar: (nuevoIndice) {
                    if (nuevoIndice == _indicePestana) return;
                    unawaited(HapticFeedback.selectionClick());
                    setState(() => _indicePestana = nuevoIndice);
                  },
                ),
              const Divider(
                height: 1,
                thickness: 0.7,
                color: Color(0x1AFFFFFF),
              ),
              if (esHorizontal)
                Expanded(child: contenidoLista)
              else
                Flexible(child: contenidoLista),
            ],
          );
        },
      ),
    );
  }

  Widget _construirContenidoLista(
    BuildContext context, {
    required EstiloControlesReproductor estiloHud,
    required bool shrinkWrap,
  }) {
    final puedeMostrarEnLinea =
        widget.alCambiarVelocidadRapida != null ||
        widget.alCambiarBoostRapido != null ||
        widget.alCambiarModoNoche != null;

    return ValueListenableBuilder<bool>(
      valueListenable: ServicioPreferencias.controlesEnLineaPanelNotifier,
      builder: (context, enLineaActivo, _) {
        final usarEnLinea = enLineaActivo && puedeMostrarEnLinea;
        final items = estiloHud.esMinimalista
            ? (_indicePestana == 0
                  ? _construirElementosRapidos(
                      context,
                      estiloHud: estiloHud,
                      usarEnLinea: usarEnLinea,
                    )
                  : _construirElementosMas(context, estiloHud: estiloHud))
            : _construirElementosEstandar(context, usarEnLinea: usarEnLinea);

        return ListView(
          key: ValueKey('${estiloHud.clave}_$_indicePestana'),
          shrinkWrap: shrinkWrap,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          children: items,
        );
      },
    );
  }

  /// Pestaña "Rápido" para modos minimalistas: tira plana de iconos,
  /// velocidad/audio compactos y accesos esenciales sin recuadros anidados.
  List<Widget> _construirElementosRapidos(
    BuildContext context, {
    required EstiloControlesReproductor estiloHud,
    required bool usarEnLinea,
  }) {
    final tieneTiraIconos =
        widget.alAlternarFavorito != null ||
        widget.alCapturarPantalla != null ||
        widget.alMostrarTemporizadorApagado != null ||
        widget.alMinimizar != null ||
        (!estiloHud.usaRielLateral && widget.alAlternarBloqueo != null);

    return <Widget>[
      if (tieneTiraIconos) ...[
        _TiraIconosRapidosMinimalista(
          esFavorito: widget.esFavorito,
          mostrarBloqueo: !estiloHud.usaRielLateral,
          alAlternarBloqueo: widget.alAlternarBloqueo,
          alAlternarFavorito: widget.alAlternarFavorito,
          alCapturarPantalla: widget.alCapturarPantalla,
          alMostrarTemporizadorApagado: widget.alMostrarTemporizadorApagado,
          alMinimizar: widget.alMinimizar,
        ),
        _divisorFino,
      ],
      if (usarEnLinea) ...[
        _SeccionControlesRapidosEnLinea(
          velocidadInicial: widget.velocidadActual,
          boostInicial: widget.boostAudioActual,
          modoNocheInicial: widget.modoNocheActivo,
          disenoPlano: true,
          alCambiarVelocidad: widget.alCambiarVelocidadRapida,
          alCambiarBoost: widget.alCambiarBoostRapido,
          alCambiarModoNoche: widget.alCambiarModoNoche,
          alAbrirVelocidadCompleta: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMostrarModalVelocidad();
          },
          alAbrirAmplificadorCompleto: widget.alMostrarAmplificadorAudio != null
              ? () {
                  unawaited(HapticFeedback.selectionClick());
                  Navigator.of(context).pop();
                  widget.alMostrarAmplificadorAudio?.call();
                }
              : null,
        ),
        _divisorFino,
      ] else ...[
        ..._construirFilasVelocidadYAudio(context, compacto: true),
        _divisorFino,
      ],
      if (widget.zoomActivo && widget.alRestablecerZoom != null)
        _ElementoOpcionPanel(
          icono: Icons.zoom_out_map_rounded,
          colorIcono: ColoresApp.acentoPrimario,
          titulo: 'Restablecer Zoom (100%)',
          compacto: true,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alRestablecerZoom?.call();
          },
        ),
      if (!estiloHud.usaRielLateral && widget.alMostrarModalPistas != null)
        _ElementoOpcionPanel(
          icono: Icons.subtitles_outlined,
          colorIcono: Colors.white,
          titulo: 'Subtítulos y Audio',
          compacto: true,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMostrarModalPistas?.call();
          },
        ),
      if (widget.alMostrarPlaylist != null)
        _FilaPlaylistConNavegacion(
          cantidadVideos: widget.cantidadVideosPlaylist,
          hayAnterior: widget.hayAnterior,
          haySiguiente: widget.haySiguiente,
          alAbrirPlaylist: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMostrarPlaylist?.call();
          },
          alVideoAnterior: widget.alVideoAnterior != null
              ? () {
                  unawaited(HapticFeedback.selectionClick());
                  Navigator.of(context).pop();
                  widget.alVideoAnterior?.call();
                }
              : null,
          alSiguienteVideo: widget.alSiguienteVideo != null
              ? () {
                  unawaited(HapticFeedback.selectionClick());
                  Navigator.of(context).pop();
                  widget.alSiguienteVideo?.call();
                }
              : null,
        ),
      if (widget.alMostrarModalAspecto != null)
        _ElementoOpcionPanel(
          icono: Icons.aspect_ratio_rounded,
          colorIcono: Colors.white,
          titulo: 'Ajuste de pantalla',
          compacto: true,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMostrarModalAspecto?.call();
          },
        ),
    ];
  }

  /// Pestaña "Más" para modos minimalistas: capítulos, sincronización,
  /// pantalla, ventana flotante, información y cambio de estilo de controles.
  List<Widget> _construirElementosMas(
    BuildContext context, {
    required EstiloControlesReproductor estiloHud,
  }) {
    final tieneSeccionMedia =
        widget.alMostrarModalCapitulos != null ||
        (widget.cantidadCapitulos > 0 && widget.alSiguienteCapitulo != null) ||
        widget.alMostrarSincronizacion != null;

    return <Widget>[
      if (widget.alMostrarModalCapitulos != null)
        _ElementoOpcionPanel(
          icono: Icons.bookmarks_rounded,
          colorIcono: widget.cantidadCapitulos > 0
              ? ColoresApp.acentoPrimario
              : Colors.white60,
          titulo: 'Capítulos / Episodios',
          subtitulo: widget.cantidadCapitulos > 0
              ? '${widget.cantidadCapitulos}'
              : '0',
          compacto: true,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMostrarModalCapitulos?.call();
          },
        ),
      if (widget.cantidadCapitulos > 0 && widget.alSiguienteCapitulo != null)
        _ElementoOpcionPanel(
          icono: Icons.skip_next_rounded,
          colorIcono: ColoresApp.acentoAmbar,
          titulo: 'Siguiente capítulo',
          compacto: true,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alSiguienteCapitulo?.call();
          },
        ),
      if (widget.alMostrarSincronizacion != null)
        _ElementoOpcionPanel(
          icono: Icons.sync_rounded,
          colorIcono: ColoresApp.acentoAmbar,
          titulo: 'Sincronizar Audio / Subs',
          compacto: true,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMostrarSincronizacion?.call();
          },
        ),
      if (tieneSeccionMedia) _divisorFino,
      _ElementoOpcionPanel(
        icono: widget.esPantallaCompletaHorizontal
            ? Icons.screen_lock_portrait_rounded
            : Icons.screen_lock_landscape_rounded,
        colorIcono: Colors.white,
        titulo: widget.esPantallaCompletaHorizontal
            ? 'Fijar en vertical'
            : 'Fijar en horizontal',
        compacto: true,
        alPresionar: () {
          unawaited(HapticFeedback.selectionClick());
          Navigator.of(context).pop();
          widget.alAlternarOrientacion();
        },
      ),
      if (widget.alLiberarOrientacion != null)
        _ElementoOpcionPanel(
          icono: Icons.screen_rotation_rounded,
          colorIcono: Colors.white,
          titulo: 'Auto-rotación libre',
          compacto: true,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alLiberarOrientacion?.call();
          },
        ),
      if (widget.alActivarPipNativo != null)
        _ElementoOpcionPanel(
          icono: Icons.picture_in_picture_alt_rounded,
          colorIcono: ColoresApp.acentoAzul,
          titulo: 'Ventana flotante (PiP)',
          compacto: true,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alActivarPipNativo?.call();
          },
        ),
      if (widget.alMostrarInfoVideo != null)
        _ElementoOpcionPanel(
          icono: Icons.info_outline_rounded,
          colorIcono: Colors.white70,
          titulo: 'Información del Video',
          compacto: true,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMostrarInfoVideo?.call();
          },
        ),
      _divisorFino,
      _ElementoOpcionPanel(
        icono: Icons.view_compact_alt_rounded,
        colorIcono: ColoresApp.acentoPrimario,
        titulo: 'Estilo de controles',
        subtitulo: estiloHud.etiqueta,
        compacto: true,
        alPresionar: () {
          unawaited(HapticFeedback.selectionClick());
          unawaited(
            ServicioPreferencias.guardarEstiloControlesReproductor(
              estiloHud.siguiente,
            ),
          );
        },
      ),
    ];
  }

  /// Lista clásica del modo Estándar (sin pestañas ni controles reubicados).
  List<Widget> _construirElementosEstandar(
    BuildContext context, {
    required bool usarEnLinea,
  }) {
    return <Widget>[
      if (usarEnLinea) ...[
        _SeccionControlesRapidosEnLinea(
          velocidadInicial: widget.velocidadActual,
          boostInicial: widget.boostAudioActual,
          modoNocheInicial: widget.modoNocheActivo,
          disenoPlano: true,
          alCambiarVelocidad: widget.alCambiarVelocidadRapida,
          alCambiarBoost: widget.alCambiarBoostRapido,
          alCambiarModoNoche: widget.alCambiarModoNoche,
          alAbrirVelocidadCompleta: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMostrarModalVelocidad();
          },
          alAbrirAmplificadorCompleto: widget.alMostrarAmplificadorAudio != null
              ? () {
                  unawaited(HapticFeedback.selectionClick());
                  Navigator.of(context).pop();
                  widget.alMostrarAmplificadorAudio?.call();
                }
              : null,
        ),
        _divisorFino,
      ],
      if (widget.zoomActivo && widget.alRestablecerZoom != null)
        _ElementoOpcionPanel(
          icono: Icons.zoom_out_map_rounded,
          colorIcono: ColoresApp.acentoPrimario,
          titulo: 'Restablecer Zoom (100%)',
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alRestablecerZoom?.call();
          },
        ),
      if (!usarEnLinea) ..._construirFilasVelocidadYAudio(context),
      if (widget.alMostrarModalCapitulos != null)
        _ElementoOpcionPanel(
          icono: Icons.bookmarks_rounded,
          colorIcono: widget.cantidadCapitulos > 0
              ? ColoresApp.acentoPrimario
              : Colors.white60,
          titulo: 'Capítulos / Episodios',
          subtitulo: widget.cantidadCapitulos > 0
              ? '${widget.cantidadCapitulos}'
              : '0',
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMostrarModalCapitulos?.call();
          },
        ),
      if (widget.cantidadCapitulos > 0 && widget.alSiguienteCapitulo != null)
        _ElementoOpcionPanel(
          icono: Icons.skip_next_rounded,
          colorIcono: ColoresApp.acentoAmbar,
          titulo: 'Siguiente capítulo',
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alSiguienteCapitulo?.call();
          },
        ),
      if (widget.alMostrarSincronizacion != null)
        _ElementoOpcionPanel(
          icono: Icons.sync_rounded,
          colorIcono: ColoresApp.acentoAmbar,
          titulo: 'Sincronizar Audio / Subs',
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMostrarSincronizacion?.call();
          },
        ),
      if (widget.alMostrarInfoVideo != null)
        _ElementoOpcionPanel(
          icono: Icons.info_outline_rounded,
          colorIcono: Colors.white70,
          titulo: 'Información del Video',
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMostrarInfoVideo?.call();
          },
        ),
      _ElementoOpcionPanel(
        icono: widget.esPantallaCompletaHorizontal
            ? Icons.screen_lock_portrait_rounded
            : Icons.screen_lock_landscape_rounded,
        colorIcono: Colors.white,
        titulo: widget.esPantallaCompletaHorizontal
            ? 'Fijar en vertical'
            : 'Fijar en horizontal',
        alPresionar: () {
          unawaited(HapticFeedback.selectionClick());
          Navigator.of(context).pop();
          widget.alAlternarOrientacion();
        },
      ),
      if (widget.alLiberarOrientacion != null)
        _ElementoOpcionPanel(
          icono: Icons.screen_rotation_rounded,
          colorIcono: Colors.white,
          titulo: 'Auto-rotación libre',
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alLiberarOrientacion?.call();
          },
        ),
      if (widget.alActivarPipNativo != null)
        _ElementoOpcionPanel(
          icono: Icons.picture_in_picture_alt_rounded,
          colorIcono: ColoresApp.acentoAzul,
          titulo: 'Ventana flotante (PiP Android)',
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alActivarPipNativo?.call();
          },
        ),
    ];
  }

  List<Widget> _construirFilasVelocidadYAudio(
    BuildContext context, {
    bool compacto = false,
  }) {
    return <Widget>[
      _ElementoOpcionPanel(
        icono: Icons.speed_rounded,
        colorIcono: Colors.white,
        titulo: 'Velocidad',
        subtitulo: '${widget.velocidadActual}x',
        compacto: compacto,
        alPresionar: () {
          unawaited(HapticFeedback.selectionClick());
          Navigator.of(context).pop();
          widget.alMostrarModalVelocidad();
        },
      ),
      if (widget.alMostrarAmplificadorAudio != null)
        _ElementoOpcionPanel(
          icono: Icons.graphic_eq_rounded,
          colorIcono: widget.boostAudioActual > 1.005 || widget.modoNocheActivo
              ? ColoresApp.acentoBoost
              : Colors.white,
          titulo: 'Amplificador / Audio',
          subtitulo: widget.modoNocheActivo
              ? 'Noche'
              : '${(widget.boostAudioActual * 100).round().clamp(100, 200)}%',
          colorSubtitulo: widget.modoNocheActivo
              ? ColoresApp.acentoAzul
              : (widget.boostAudioActual > 1.005
                    ? ColoresApp.acentoBoost
                    : null),
          compacto: compacto,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMostrarAmplificadorAudio?.call();
          },
        ),
    ];
  }
}

/// Selector segmentado ultraligero de 2 pestañas (`Rápido` | `Más`) para el panel
/// en modos minimalistas. Sin bordes pesados y respetando animación reducida.
class _SelectorPestanasPanel extends StatelessWidget {
  final int indiceActivo;
  final ValueChanged<int> alSeleccionar;

  const _SelectorPestanasPanel({
    required this.indiceActivo,
    required this.alSeleccionar,
  });

  @override
  Widget build(BuildContext context) {
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);
    final duracion = sinAnimacion
        ? Duration.zero
        : const Duration(milliseconds: 140);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 12, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Padding(
          padding: const EdgeInsets.all(2.5),
          child: Row(
            children: [
              Expanded(
                child: _PastillaPestanaPanel(
                  etiqueta: 'Rápido',
                  seleccionada: indiceActivo == 0,
                  duracion: duracion,
                  alPresionar: () => alSeleccionar(0),
                ),
              ),
              const SizedBox(width: 2.5),
              Expanded(
                child: _PastillaPestanaPanel(
                  etiqueta: 'Más',
                  seleccionada: indiceActivo == 1,
                  duracion: duracion,
                  alPresionar: () => alSeleccionar(1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PastillaPestanaPanel extends StatelessWidget {
  final String etiqueta;
  final bool seleccionada;
  final Duration duracion;
  final VoidCallback alPresionar;

  const _PastillaPestanaPanel({
    required this.etiqueta,
    required this.seleccionada,
    required this.duracion,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: seleccionada,
      label: 'Pestaña $etiqueta',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: alPresionar,
          borderRadius: BorderRadius.circular(8),
          child: AnimatedContainer(
            duration: duracion,
            curve: Curves.easeOutCubic,
            height: 29,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: seleccionada
                  ? ColoresApp.acentoPrimario.withValues(alpha: 0.24)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              etiqueta,
              maxLines: 1,
              style: TextStyle(
                color: seleccionada ? Colors.white : Colors.white60,
                fontSize: 12,
                fontWeight: seleccionada ? FontWeight.w700 : FontWeight.w500,
                letterSpacing: 0.15,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tira limpia de solo iconos sin recuadros ni texto repetitivo para las acciones
/// rápidas reubicadas desde la barra superior (bloqueo, favorito, captura, timer y mini).
class _TiraIconosRapidosMinimalista extends StatefulWidget {
  final bool esFavorito;
  final bool mostrarBloqueo;
  final VoidCallback? alAlternarBloqueo;
  final VoidCallback? alAlternarFavorito;
  final VoidCallback? alCapturarPantalla;
  final VoidCallback? alMostrarTemporizadorApagado;
  final VoidCallback? alMinimizar;

  const _TiraIconosRapidosMinimalista({
    required this.esFavorito,
    required this.mostrarBloqueo,
    this.alAlternarBloqueo,
    this.alAlternarFavorito,
    this.alCapturarPantalla,
    this.alMostrarTemporizadorApagado,
    this.alMinimizar,
  });

  @override
  State<_TiraIconosRapidosMinimalista> createState() =>
      _TiraIconosRapidosMinimalistaState();
}

class _TiraIconosRapidosMinimalistaState
    extends State<_TiraIconosRapidosMinimalista> {
  late bool _esFavorito;

  @override
  void initState() {
    super.initState();
    _esFavorito = widget.esFavorito;
  }

  @override
  Widget build(BuildContext context) {
    final botones = <Widget>[
      if (widget.mostrarBloqueo && widget.alAlternarBloqueo != null)
        _IconoAccionLimpio(
          icono: Icons.lock_outline_rounded,
          tooltip: 'Bloquear pantalla',
          colorIcono: Colors.white,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alAlternarBloqueo?.call();
          },
        ),
      if (widget.alAlternarFavorito != null)
        _IconoAccionLimpio(
          icono: _esFavorito ? Icons.star_rounded : Icons.star_outline_rounded,
          tooltip: _esFavorito ? 'Quitar de favoritos' : 'Favorito',
          colorIcono: _esFavorito ? const Color(0xFFFFD700) : Colors.white70,
          resaltado: _esFavorito,
          colorResaltado: const Color(0xFFFFD700),
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            setState(() => _esFavorito = !_esFavorito);
            widget.alAlternarFavorito?.call();
          },
        ),
      if (widget.alCapturarPantalla != null)
        _IconoAccionLimpio(
          icono: Icons.camera_alt_outlined,
          tooltip: 'Capturar fotograma HD',
          colorIcono: Colors.white70,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alCapturarPantalla?.call();
          },
        ),
      if (widget.alMostrarTemporizadorApagado != null)
        _IconoAccionLimpio(
          icono: Icons.bedtime_outlined,
          tooltip: 'Temporizador de apagado',
          colorIcono: Colors.white70,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMostrarTemporizadorApagado?.call();
          },
        ),
      if (widget.alMinimizar != null)
        _IconoAccionLimpio(
          icono: Icons.keyboard_arrow_down_rounded,
          tooltip: 'Minimizar reproductor',
          colorIcono: Colors.white70,
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            Navigator.of(context).pop();
            widget.alMinimizar?.call();
          },
        ),
    ];

    if (botones.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: botones,
      ),
    );
  }
}

class _IconoAccionLimpio extends StatelessWidget {
  final IconData icono;
  final String tooltip;
  final Color colorIcono;
  final bool resaltado;
  final Color? colorResaltado;
  final VoidCallback alPresionar;

  const _IconoAccionLimpio({
    required this.icono,
    required this.tooltip,
    required this.colorIcono,
    this.resaltado = false,
    this.colorResaltado,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    final acento = colorResaltado ?? ColoresApp.acentoPrimario;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: resaltado,
        label: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: alPresionar,
            borderRadius: BorderRadius.circular(18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: resaltado
                    ? acento.withValues(alpha: 0.16)
                    : Colors.white.withValues(alpha: 0.05),
              ),
              child: SizedBox(
                width: 36,
                height: 36,
                child: Icon(icono, color: colorIcono, size: 19),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fila limpia de "Lista de videos" con botones compactos `<` y `>` integrados
/// a la derecha para cambiar de video sin ocupar una fila extra en el panel.
class _FilaPlaylistConNavegacion extends StatelessWidget {
  final int cantidadVideos;
  final bool hayAnterior;
  final bool haySiguiente;
  final VoidCallback alAbrirPlaylist;
  final VoidCallback? alVideoAnterior;
  final VoidCallback? alSiguienteVideo;

  const _FilaPlaylistConNavegacion({
    required this.cantidadVideos,
    required this.hayAnterior,
    required this.haySiguiente,
    required this.alAbrirPlaylist,
    this.alVideoAnterior,
    this.alSiguienteVideo,
  });

  @override
  Widget build(BuildContext context) {
    final mostrarFlechas =
        cantidadVideos > 1 &&
        (alVideoAnterior != null || alSiguienteVideo != null);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          children: [
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: alAbrirPlaylist,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 6, 8),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.playlist_play_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 11),
                        const Expanded(
                          child: Text(
                            'Lista de videos',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (mostrarFlechas) ...[
              _BotonFlechaPlaylist(
                icono: Icons.chevron_left_rounded,
                tooltip: 'Video anterior',
                habilitado: hayAnterior && alVideoAnterior != null,
                alPresionar: alVideoAnterior,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  '$cantidadVideos',
                  style: TextStyle(
                    color: ColoresApp.acentoPrimario,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              _BotonFlechaPlaylist(
                icono: Icons.chevron_right_rounded,
                tooltip: 'Siguiente video',
                habilitado: haySiguiente && alSiguienteVideo != null,
                alPresionar: alSiguienteVideo,
              ),
            ] else if (cantidadVideos > 1)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 10),
                child: Text(
                  '$cantidadVideos',
                  style: TextStyle(
                    color: ColoresApp.acentoPrimario,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BotonFlechaPlaylist extends StatelessWidget {
  final IconData icono;
  final String tooltip;
  final bool habilitado;
  final VoidCallback? alPresionar;

  const _BotonFlechaPlaylist({
    required this.icono,
    required this.tooltip,
    required this.habilitado,
    this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: habilitado,
        label: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: habilitado ? alPresionar : null,
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 30,
              height: 30,
              child: Icon(
                icono,
                size: 20,
                color: habilitado ? Colors.white : Colors.white24,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bloque compacto de controles rápidos en línea (velocidad, boost y Modo Noche)
/// que aplica cambios en tiempo real sin cerrar el panel lateral.
class _SeccionControlesRapidosEnLinea extends StatefulWidget {
  final double velocidadInicial;
  final double boostInicial;
  final bool modoNocheInicial;
  final bool disenoPlano;
  final ValueChanged<double>? alCambiarVelocidad;
  final ValueChanged<double>? alCambiarBoost;
  final ValueChanged<bool>? alCambiarModoNoche;
  final VoidCallback alAbrirVelocidadCompleta;
  final VoidCallback? alAbrirAmplificadorCompleto;

  const _SeccionControlesRapidosEnLinea({
    required this.velocidadInicial,
    required this.boostInicial,
    required this.modoNocheInicial,
    this.disenoPlano = false,
    this.alCambiarVelocidad,
    this.alCambiarBoost,
    this.alCambiarModoNoche,
    required this.alAbrirVelocidadCompleta,
    this.alAbrirAmplificadorCompleto,
  });

  @override
  State<_SeccionControlesRapidosEnLinea> createState() =>
      _SeccionControlesRapidosEnLineaState();
}

class _SeccionControlesRapidosEnLineaState
    extends State<_SeccionControlesRapidosEnLinea> {
  static const List<double> _presetsVelocidad = <double>[
    0.75,
    1.0,
    1.25,
    1.5,
    2.0,
  ];
  static const List<double> _presetsBoost = <double>[1.0, 1.5, 2.0];

  late double _velocidad;
  late double _boost;
  late bool _modoNoche;

  @override
  void initState() {
    super.initState();
    _velocidad = widget.velocidadInicial;
    _boost = widget.boostInicial;
    _modoNoche = widget.modoNocheInicial;
  }

  String _etiquetaVelocidad(double v) {
    if (v == 1.0) return '1x';
    if (v == 2.0) return '2x';
    return '${v}x';
  }

  @override
  Widget build(BuildContext context) {
    final contenido = Padding(
      padding: widget.disenoPlano
          ? const EdgeInsets.fromLTRB(6, 4, 6, 4)
          : const EdgeInsets.fromLTRB(9, 8, 9, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.alCambiarVelocidad != null) ...[
            Row(
              children: [
                const Icon(
                  Icons.speed_rounded,
                  color: Colors.white60,
                  size: 14.5,
                ),
                const SizedBox(width: 6),
                const Text(
                  'Velocidad',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: widget.alAbrirVelocidadCompleta,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    child: Text(
                      '${_velocidad}x ▾',
                      style: TextStyle(
                        color: ColoresApp.acentoPrimario,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                for (var i = 0; i < _presetsVelocidad.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: _ChipControlEnLinea(
                      etiqueta: _etiquetaVelocidad(_presetsVelocidad[i]),
                      activo: (_velocidad - _presetsVelocidad[i]).abs() < 0.02,
                      colorActivo: ColoresApp.acentoPrimario,
                      disenoPlano: widget.disenoPlano,
                      alPresionar: () {
                        final nueva = _presetsVelocidad[i];
                        unawaited(HapticFeedback.selectionClick());
                        setState(() => _velocidad = nueva);
                        widget.alCambiarVelocidad?.call(nueva);
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
          if (widget.alCambiarBoost != null ||
              widget.alCambiarModoNoche != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.graphic_eq_rounded,
                  color: _boost > 1.005
                      ? ColoresApp.acentoBoost
                      : Colors.white60,
                  size: 14.5,
                ),
                const SizedBox(width: 6),
                const Text(
                  'Audio rápido',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                if (widget.alAbrirAmplificadorCompleto != null)
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: widget.alAbrirAmplificadorCompleto,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      child: Text(
                        'Más ▾',
                        style: TextStyle(
                          color: ColoresApp.acentoBoost,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                if (widget.alCambiarBoost != null)
                  for (var i = 0; i < _presetsBoost.length; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      child: _ChipControlEnLinea(
                        etiqueta: '${(_presetsBoost[i] * 100).round()}%',
                        activo: (_boost - _presetsBoost[i]).abs() < 0.05,
                        colorActivo: _presetsBoost[i] > 1.0
                            ? ColoresApp.acentoBoost
                            : ColoresApp.acentoPrimario,
                        disenoPlano: widget.disenoPlano,
                        alPresionar: () {
                          final nuevo = _presetsBoost[i];
                          unawaited(HapticFeedback.selectionClick());
                          setState(() => _boost = nuevo);
                          widget.alCambiarBoost?.call(nuevo);
                        },
                      ),
                    ),
                  ],
                if (widget.alCambiarModoNoche != null) ...[
                  if (widget.alCambiarBoost != null) const SizedBox(width: 4),
                  Expanded(
                    flex: 2,
                    child: _ChipControlEnLinea(
                      etiqueta: 'Noche',
                      icono: Icons.nightlight_round,
                      activo: _modoNoche,
                      colorActivo: ColoresApp.acentoAzul,
                      disenoPlano: widget.disenoPlano,
                      alPresionar: () {
                        final nuevo = !_modoNoche;
                        unawaited(HapticFeedback.selectionClick());
                        setState(() => _modoNoche = nuevo);
                        widget.alCambiarModoNoche?.call(nuevo);
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );

    if (widget.disenoPlano) return contenido;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
          width: 0.85,
        ),
      ),
      child: contenido,
    );
  }
}

class _ChipControlEnLinea extends StatelessWidget {
  final String etiqueta;
  final IconData? icono;
  final bool activo;
  final Color colorActivo;
  final bool disenoPlano;
  final VoidCallback alPresionar;

  const _ChipControlEnLinea({
    required this.etiqueta,
    this.icono,
    required this.activo,
    required this.colorActivo,
    this.disenoPlano = false,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: activo,
      label: etiqueta,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: alPresionar,
          borderRadius: BorderRadius.circular(8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: activo
                  ? colorActivo.withValues(alpha: 0.24)
                  : Colors.white.withValues(alpha: disenoPlano ? 0.055 : 0.06),
              borderRadius: BorderRadius.circular(8),
              border: (!disenoPlano || activo)
                  ? Border.all(
                      color: activo
                          ? colorActivo.withValues(alpha: 0.65)
                          : Colors.white.withValues(alpha: 0.12),
                      width: activo ? 1.0 : 0.8,
                    )
                  : null,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: disenoPlano ? 29 : 32),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icono != null) ...[
                      Icon(
                        icono,
                        size: 11.5,
                        color: activo ? colorActivo : Colors.white70,
                      ),
                      const SizedBox(width: 3),
                    ],
                    Flexible(
                      child: Text(
                        etiqueta,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.clip,
                        style: TextStyle(
                          color: activo ? colorActivo : Colors.white70,
                          fontSize: 10.5,
                          fontWeight: activo
                              ? FontWeight.w700
                              : FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ElementoOpcionPanel extends StatelessWidget {
  final IconData icono;
  final Color colorIcono;
  final String titulo;
  final String? subtitulo;
  final Color? colorSubtitulo;
  final bool compacto;
  final VoidCallback alPresionar;

  const _ElementoOpcionPanel({
    required this.icono,
    required this.colorIcono,
    required this.titulo,
    this.subtitulo,
    this.colorSubtitulo,
    this.compacto = false,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compacto ? 1 : 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: alPresionar,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compacto ? 40 : 44),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 10,
                vertical: compacto ? 8 : 10,
              ),
              child: Row(
                children: [
                  Icon(icono, color: colorIcono, size: compacto ? 19 : 20),
                  SizedBox(width: compacto ? 11 : 12),
                  Expanded(
                    child: Text(
                      titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compacto ? 13 : 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (subtitulo != null)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        child: Text(
                          subtitulo!,
                          style: TextStyle(
                            color: colorSubtitulo ?? ColoresApp.acentoPrimario,
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            fontFeatures: const [FontFeature.tabularFigures()],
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
