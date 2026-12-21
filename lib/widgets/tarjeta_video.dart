import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constantes/colores_app.dart';
import '../modelos/modelo_video.dart';
import '../servicios/servicio_duracion_video.dart';
import '../servicios/servicio_gestor_archivos.dart';
import '../servicios/servicio_miniaturas_video.dart';
import '../servicios/servicio_preferencias.dart';
import 'dialogo_informacion_video.dart';
import 'dialogos_gestor_archivos.dart';

/// Maneja de forma compartida las acciones del menú contextual de una tarjeta de video.
Future<void> _manejarOpcionMenuVideo({
  required BuildContext context,
  required String opcion,
  required ModeloVideo video,
  required VoidCallback alPresionar,
  VoidCallback? alReiniciarProgreso,
  VoidCallback? alAlternarFavorito,
  VoidCallback? alActualizar,
}) async {
  if (opcion == 'reproducir') {
    alPresionar();
    return;
  }

  if (opcion == 'renombrar') {
    final resultado = await DialogosGestorArchivos.mostrarRenombrarVideo(
      context,
      video: video,
    );
    if (resultado != null && resultado.exito) {
      alActualizar?.call();
    }
    return;
  }

  if (opcion == 'cortar') {
    unawaited(HapticFeedback.selectionClick());
    ServicioGestorArchivos.cortarVideos([video.ruta]);
    if (context.mounted) {
      DialogosGestorArchivos.mostrarAviso(
        context,
        'Video cortado. Abre una carpeta y pulsa "Pegar aquí".',
      );
    }
    return;
  }

  if (opcion == 'copiar') {
    unawaited(HapticFeedback.selectionClick());
    ServicioGestorArchivos.copiarVideos([video.ruta]);
    if (context.mounted) {
      DialogosGestorArchivos.mostrarAviso(
        context,
        'Video copiado. Abre una carpeta y pulsa "Pegar aquí".',
      );
    }
    return;
  }

  if (opcion == 'favorito') {
    final nuevo = await ServicioPreferencias.alternarFavorito(video.ruta);
    video.esFavorito = nuevo;
    alAlternarFavorito?.call();
    alActualizar?.call();
    return;
  }

  if (opcion == 'marcar_visto') {
    if (video.duracionTotalMs <= 0) {
      final duracionDetectada = await ServicioDuracionVideo.obtenerDuracion(
        video,
      );
      if (duracionDetectada > 0) {
        video.duracionTotalMs = duracionDetectada;
      }
    }
    final nuevo = await ServicioPreferencias.alternarCompletado(
      video.ruta,
      duracionTotalMs: video.duracionTotalMs,
    );
    video.estaCompletado = nuevo;
    video.posicionGuardadaMs = 0;
    alActualizar?.call();
    alReiniciarProgreso?.call();
    return;
  }

  if (opcion == 'info') {
    if (video.duracionTotalMs <= 0) {
      final duracionDetectada = await ServicioDuracionVideo.obtenerDuracion(
        video,
      );
      if (duracionDetectada > 0) {
        video.duracionTotalMs = duracionDetectada;
      }
    }
    if (context.mounted) {
      await DialogoInformacionVideo.mostrar(
        context,
        video,
        usarOpacidadConfigurable: false,
      );
    }
    return;
  }

  if (opcion == 'reiniciar') {
    await ServicioPreferencias.borrarProgresoVideo(video.ruta);
    video.posicionGuardadaMs = 0;
    video.estaCompletado = false;
    alActualizar?.call();
    alReiniciarProgreso?.call();
    return;
  }

  if (opcion == 'copiar_ruta') {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: video.ruta));
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Ruta copiada al portapapeles'),
        duration: Duration(seconds: 1),
      ),
    );
  }
}

/// Construye las opciones compartidas del menú contextual de tarjetas de video.
List<PopupMenuEntry<String>> _construirOpcionesMenuVideo({
  required ModeloVideo video,
  required bool estaCompletado,
  required bool tieneProgreso,
}) {
  return [
    PopupMenuItem(
      value: 'reproducir',
      child: Row(
        children: [
          Icon(
            Icons.play_arrow_rounded,
            color: ColoresApp.acentoPrimario,
            size: 18,
          ),
          const SizedBox(width: 10),
          const Flexible(
            child: Text('Reproducir', overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    ),
    PopupMenuItem(
      value: 'renombrar',
      child: Row(
        children: [
          Icon(
            Icons.edit_rounded,
            color: ColoresApp.acentoSecundario,
            size: 18,
          ),
          const SizedBox(width: 10),
          const Flexible(
            child: Text('Renombrar', overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    ),
    PopupMenuItem(
      value: 'cortar',
      child: Row(
        children: [
          Icon(
            Icons.content_cut_rounded,
            color: ColoresApp.acentoAmbar,
            size: 18,
          ),
          const SizedBox(width: 10),
          const Flexible(
            child: Text('Cortar', overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    ),
    PopupMenuItem(
      value: 'copiar',
      child: Row(
        children: [
          Icon(
            Icons.content_copy_rounded,
            color: ColoresApp.acentoAzul,
            size: 18,
          ),
          const SizedBox(width: 10),
          const Flexible(
            child: Text('Copiar', overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    ),
    PopupMenuItem(
      value: 'favorito',
      child: Row(
        children: [
          Icon(
            video.esFavorito ? Icons.star_rounded : Icons.star_outline_rounded,
            color: ColoresApp.acentoFavorito,
            size: 18,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              video.esFavorito ? 'Quitar de Favoritos' : 'Añadir a Favoritos',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    ),
    PopupMenuItem(
      value: 'marcar_visto',
      child: Row(
        children: [
          Icon(
            estaCompletado
                ? Icons.unpublished_outlined
                : Icons.check_circle_outline_rounded,
            color: ColoresApp.acentoVerde,
            size: 18,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              estaCompletado ? 'Marcar como no visto' : 'Marcar como visto',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    ),
    const PopupMenuItem(
      value: 'info',
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: Colors.white70,
            size: 18,
          ),
          SizedBox(width: 10),
          Flexible(
            child: Text(
              'Información del video',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    ),
    if (tieneProgreso || estaCompletado)
      PopupMenuItem(
        value: 'reiniciar',
        child: Row(
          children: [
            Icon(
              Icons.replay_rounded,
              color: ColoresApp.acentoAmbar,
              size: 18,
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'Reiniciar progreso',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    const PopupMenuItem(
      value: 'copiar_ruta',
      child: Row(
        children: [
          Icon(
            Icons.copy_rounded,
            color: ColoresApp.textoSecundario,
            size: 18,
          ),
          SizedBox(width: 10),
          Flexible(
            child: Text('Copiar ruta', overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    ),
  ];
}

/// Resuelve la duración de un video de forma sincrónica si está en caché
/// o mediante un único FutureBuilder por tarjeta si aún debe extraerse.
class _ResolvedorDuracionVideo extends StatelessWidget {
  final ModeloVideo video;
  final Widget Function(BuildContext context, int duracionMs) builder;

  const _ResolvedorDuracionVideo({
    required this.video,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    final enMemoria = ServicioDuracionVideo.obtenerDuracionEnMemoria(video);
    if (enMemoria != null) {
      return builder(context, enMemoria);
    }

    return FutureBuilder<int>(
      future: ServicioDuracionVideo.obtenerDuracion(video),
      builder: (context, snapshot) {
        final duracionMs = snapshot.data ?? video.duracionTotalMs;
        return builder(context, duracionMs);
      },
    );
  }
}

/// Elemento de lista cinemático con miniatura 16:9, duración sobrepuesta
/// y progreso incrustado (60/120 FPS y decodificación acotada).
class TarjetaVideo extends StatelessWidget {
  final ModeloVideo video;
  final VoidCallback alPresionar;
  final VoidCallback? alMantenerPresionado;
  final bool modoSeleccion;
  final bool estaSeleccionado;
  final VoidCallback? alReiniciarProgreso;
  final VoidCallback? alAlternarFavorito;
  final VoidCallback? alActualizar;

  const TarjetaVideo({
    super.key,
    required this.video,
    required this.alPresionar,
    this.alMantenerPresionado,
    this.modoSeleccion = false,
    this.estaSeleccionado = false,
    this.alReiniciarProgreso,
    this.alAlternarFavorito,
    this.alActualizar,
  });

  @override
  Widget build(BuildContext context) {
    final estaCompletado = video.estaCompletado;
    final tieneProgreso = video.tieneProgreso;
    final porcentaje = video.porcentajeVisto;
    final esFavorito = video.esFavorito;

    return _ResolvedorDuracionVideo(
      video: video,
      builder: (context, duracionMs) {
        final textoDuracion = ModeloVideo.formatearTiempo(duracionMs);

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3.5),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: estaSeleccionado
                  ? ColoresApp.acentoPrimario.withValues(alpha: 0.14)
                  : ColoresApp.fondoTarjeta,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: estaSeleccionado
                    ? ColoresApp.acentoPrimario
                    : ColoresApp.bordeSutil,
                width: estaSeleccionado ? 1.3 : 0.9,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: alPresionar,
              onLongPress: alMantenerPresionado,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(9, 7, 4, 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Miniatura 16:9 panorámica (114 x 64 px) con un único clip hardEdge
                    SizedBox(
                      width: 114,
                      height: 64,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        clipBehavior: Clip.hardEdge,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ColoredBox(
                              color: ColoresApp.fondoSecundario,
                              child: _construirImagenMiniatura(
                                tieneProgreso,
                                estaCompletado,
                              ),
                            ),

                            // Badge sutil de favorito en esquina superior derecha
                            if (esFavorito)
                              const Positioned(
                                top: 4,
                                right: 4,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: ColoresApp.fondoPastillaTiempo,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.all(2.5),
                                    child: Icon(
                                      Icons.star_rounded,
                                      color: ColoresApp.acentoFavorito,
                                      size: 11,
                                    ),
                                  ),
                                ),
                              ),

                            // Pastilla de duración en esquina inferior derecha
                            if (duracionMs > 0)
                              Positioned(
                                bottom: 4,
                                right: 4,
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
                                      textoDuracion,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.1,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                            // Barra delgada de progreso incrustada dentro del mismo clip
                            if (estaCompletado || tieneProgreso)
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
                                      widthFactor: estaCompletado
                                          ? 1.0
                                          : porcentaje.clamp(0.0, 1.0),
                                      heightFactor: 1.0,
                                      child: ColoredBox(
                                        color: estaCompletado
                                            ? ColoresApp.acentoVerde
                                            : ColoresApp.acentoPrimario,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Título y metadatos de duración (sin peso/tamaño de archivo)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            video.nombreSinExtension,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: ColoresApp.textoPrincipal,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              height: 1.22,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (estaCompletado)
                            Row(
                              children: [
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: ColoresApp.acentoVerde,
                                  size: 13,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    duracionMs > 0
                                        ? 'Completado  •  $textoDuracion'
                                        : 'Completado',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: ColoresApp.acentoVerde,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else if (tieneProgreso)
                            Row(
                              children: [
                                Icon(
                                  Icons.play_circle_outline_rounded,
                                  color: ColoresApp.acentoAmbar,
                                  size: 13,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    duracionMs > 0
                                        ? '${video.tiempoGuardadoLegible} / $textoDuracion'
                                        : video.tiempoGuardadoLegible,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: ColoresApp.acentoAmbar,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else
                            Row(
                              children: [
                                const Icon(
                                  Icons.schedule_rounded,
                                  color: ColoresApp.textoSecundario,
                                  size: 13,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  duracionMs > 0 ? textoDuracion : '--:--',
                                  style: const TextStyle(
                                    color: ColoresApp.textoSecundario,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),

                    // Indicador de selección o menú contextual refinado (⋮)
                    if (modoSeleccion)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Icon(
                          estaSeleccionado
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: estaSeleccionado
                              ? ColoresApp.acentoPrimario
                              : ColoresApp.textoSecundario,
                          size: 22,
                        ),
                      )
                    else
                      PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_vert_rounded,
                        color: ColoresApp.textoSecundario,
                        size: 20,
                      ),
                      color: ColoresApp.fondoTarjetaElevada,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(
                          color: ColoresApp.bordeElevado,
                          width: 1,
                        ),
                      ),
                      onSelected: (opcion) => _manejarOpcionMenuVideo(
                        context: context,
                        opcion: opcion,
                        video: video,
                        alPresionar: alPresionar,
                        alReiniciarProgreso: alReiniciarProgreso,
                        alAlternarFavorito: alAlternarFavorito,
                        alActualizar: alActualizar,
                      ),
                      itemBuilder: (ctx) => _construirOpcionesMenuVideo(
                        video: video,
                        estaCompletado: estaCompletado,
                        tieneProgreso: tieneProgreso,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _construirImagenMiniatura(bool tieneProgreso, bool estaCompletado) {
    final enMemoria = ServicioMiniaturasVideo.obtenerMiniaturaEnMemoria(video);
    if (enMemoria != null) {
      return Image.file(
        File(enMemoria),
        fit: BoxFit.cover,
        cacheWidth: 260,
        cacheHeight: 146,
        filterQuality: FilterQuality.low,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) =>
            _iconoVideo(tieneProgreso, estaCompletado),
      );
    }

    return FutureBuilder<String?>(
      future: ServicioMiniaturasVideo.obtenerMiniatura(video),
      builder: (context, snapshot) {
        final rutaMiniatura = snapshot.data;
        if (rutaMiniatura == null) {
          return _iconoVideo(tieneProgreso, estaCompletado);
        }
        return Image.file(
          File(rutaMiniatura),
          fit: BoxFit.cover,
          cacheWidth: 260,
          cacheHeight: 146,
          filterQuality: FilterQuality.low,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) =>
              _iconoVideo(tieneProgreso, estaCompletado),
        );
      },
    );
  }

  Widget _iconoVideo(bool tieneProgreso, bool estaCompletado) {
    return Center(
      child: Icon(
        Icons.movie_filter_outlined,
        color: estaCompletado
            ? ColoresApp.acentoVerde
            : (tieneProgreso
                  ? ColoresApp.acentoAmbar
                  : ColoresApp.textoAtenuado),
        size: 26,
      ),
    );
  }
}

/// Tarjeta visual para el modo de visualización en Cuadrícula de 2 columnas (Grid View).
class TarjetaVideoCuadricula extends StatelessWidget {
  final ModeloVideo video;
  final VoidCallback alPresionar;
  final VoidCallback? alMantenerPresionado;
  final bool modoSeleccion;
  final bool estaSeleccionado;
  final VoidCallback? alReiniciarProgreso;
  final VoidCallback? alAlternarFavorito;
  final VoidCallback? alActualizar;

  const TarjetaVideoCuadricula({
    super.key,
    required this.video,
    required this.alPresionar,
    this.alMantenerPresionado,
    this.modoSeleccion = false,
    this.estaSeleccionado = false,
    this.alReiniciarProgreso,
    this.alAlternarFavorito,
    this.alActualizar,
  });

  @override
  Widget build(BuildContext context) {
    final estaCompletado = video.estaCompletado;
    final tieneProgreso = video.tieneProgreso;
    final porcentaje = video.porcentajeVisto;
    final esFavorito = video.esFavorito;

    return _ResolvedorDuracionVideo(
      video: video,
      builder: (context, duracionMs) {
        final textoDuracion = ModeloVideo.formatearTiempo(duracionMs);
        final String textoMeta;
        if (estaCompletado) {
          textoMeta = duracionMs > 0
              ? 'Completado • $textoDuracion'
              : 'Completado';
        } else if (tieneProgreso) {
          textoMeta = duracionMs > 0
              ? '${video.tiempoGuardadoLegible} / $textoDuracion'
              : video.tiempoGuardadoLegible;
        } else {
          textoMeta = duracionMs > 0 ? textoDuracion : '--:--';
        }

        return DecoratedBox(
          decoration: BoxDecoration(
            color: estaSeleccionado
                ? ColoresApp.acentoPrimario.withValues(alpha: 0.14)
                : ColoresApp.fondoTarjeta,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: estaSeleccionado
                  ? ColoresApp.acentoPrimario
                  : (esFavorito
                        ? ColoresApp.acentoFavorito.withValues(alpha: 0.42)
                        : ColoresApp.bordeSutil),
              width: estaSeleccionado ? 1.5 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: alPresionar,
            onLongPress: alMantenerPresionado,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Vista previa de miniatura 16:9 con un único clip hardEdge
                Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(11),
                    ),
                    clipBehavior: Clip.hardEdge,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(
                          color: ColoresApp.fondoSecundario,
                          child: _construirImagen(tieneProgreso),
                        ),

                        // Scrim sutil en la base para legibilidad de pastillas
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: 34,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.52),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Duración en esquina inferior derecha estilo YouTube/Netflix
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
                                  vertical: 2,
                                ),
                                child: Text(
                                  textoDuracion,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                        // Insignia de favorito
                        if (esFavorito)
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
                                  size: 13,
                                ),
                              ),
                            ),
                          ),

                        // Barra de progreso incrustada en la base de la miniatura
                        if (estaCompletado || tieneProgreso)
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
                                  widthFactor: estaCompletado
                                      ? 1.0
                                      : porcentaje.clamp(0.0, 1.0),
                                  heightFactor: 1.0,
                                  child: ColoredBox(
                                    color: estaCompletado
                                        ? ColoresApp.acentoVerde
                                        : ColoresApp.acentoPrimario,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // Título y metadatos limpios (duración, sin tamaño de archivo)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        video.nombreSinExtension,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ColoresApp.textoPrincipal,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              textoMeta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: estaCompletado
                                    ? ColoresApp.acentoVerde
                                    : (tieneProgreso
                                          ? ColoresApp.acentoAmbar
                                          : ColoresApp.textoSecundario),
                                fontSize: 11,
                                fontWeight: estaCompletado || tieneProgreso
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          if (modoSeleccion)
                            Icon(
                              estaSeleccionado
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 18,
                              color: estaSeleccionado
                                  ? ColoresApp.acentoPrimario
                                  : ColoresApp.textoSecundario,
                            )
                          else
                            PopupMenuButton<String>(
                            icon: const Icon(
                              Icons.more_vert_rounded,
                              size: 16,
                              color: ColoresApp.textoSecundario,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: 'Opciones',
                            color: ColoresApp.fondoTarjetaElevada,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(
                                color: ColoresApp.bordeElevado,
                                width: 1,
                              ),
                            ),
                            onSelected: (opcion) => _manejarOpcionMenuVideo(
                              context: context,
                              opcion: opcion,
                              video: video,
                              alPresionar: alPresionar,
                              alReiniciarProgreso: alReiniciarProgreso,
                              alAlternarFavorito: alAlternarFavorito,
                              alActualizar: alActualizar,
                            ),
                            itemBuilder: (ctx) => _construirOpcionesMenuVideo(
                              video: video,
                              estaCompletado: estaCompletado,
                              tieneProgreso: tieneProgreso,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _construirImagen(bool tieneProgreso) {
    final enMemoria = ServicioMiniaturasVideo.obtenerMiniaturaEnMemoria(video);
    if (enMemoria != null) {
      return Image.file(
        File(enMemoria),
        fit: BoxFit.cover,
        cacheWidth: 420,
        cacheHeight: 236,
        filterQuality: FilterQuality.low,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _fallbackIcono(),
      );
    }

    return FutureBuilder<String?>(
      future: ServicioMiniaturasVideo.obtenerMiniatura(video),
      builder: (context, snapshot) {
        final rutaMiniatura = snapshot.data;
        if (rutaMiniatura == null) {
          return _fallbackIcono();
        }
        return Image.file(
          File(rutaMiniatura),
          fit: BoxFit.cover,
          cacheWidth: 420,
          cacheHeight: 236,
          filterQuality: FilterQuality.low,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) => _fallbackIcono(),
        );
      },
    );
  }

  Widget _fallbackIcono() {
    return Container(
      color: ColoresApp.fondoSecundario,
      child: const Center(
        child: Icon(
          Icons.movie_outlined,
          color: ColoresApp.textoAtenuado,
          size: 32,
        ),
      ),
    );
  }
}
