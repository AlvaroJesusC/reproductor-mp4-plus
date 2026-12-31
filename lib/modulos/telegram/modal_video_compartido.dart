import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../constantes/colores_app.dart';
import '../../modelos/modelo_carpeta_video.dart';
import '../../modelos/modelo_video.dart';
import '../../servicios/servicio_gestor_archivos.dart';
import '../../widgets/dialogos_gestor_archivos.dart';
import '../../widgets/micro_interacciones.dart';
import 'modelo_video_compartido.dart';
import 'selector_carpeta_destino.dart';
import 'servicio_compartido_nativo.dart';

/// Resultado de la hoja modal de videos compartidos desde Telegram u otras apps.
@immutable
class ResultadoModalCompartido {
  final bool guardado;
  final bool soloReproducir;
  final String? mensaje;
  final List<String> rutasGuardadas;
  final ModeloVideo? videoTemporalParaReproducir;

  const ResultadoModalCompartido({
    this.guardado = false,
    this.soloReproducir = false,
    this.mensaje,
    this.rutasGuardadas = const [],
    this.videoTemporalParaReproducir,
  });
}

/// Hoja modal inferior cinemática que aparece al compartir 1 o varios videos
/// desde Telegram hacia Reproductor MP4, permitiendo renombrar, elegir carpeta
/// con 1 toque, guardar por stream con progreso en vivo o solo reproducir.
class ModalVideoCompartido extends StatefulWidget {
  final LoteCompartidoRecibido lote;
  final List<ModeloCarpetaVideo> carpetasBiblioteca;

  const ModalVideoCompartido({
    super.key,
    required this.lote,
    required this.carpetasBiblioteca,
  });

  static Future<ResultadoModalCompartido?> mostrar(
    BuildContext context, {
    required LoteCompartidoRecibido lote,
    required List<ModeloCarpetaVideo> carpetasBiblioteca,
  }) {
    return showModalBottomSheet<ResultadoModalCompartido>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ModalVideoCompartido(
        lote: lote,
        carpetasBiblioteca: carpetasBiblioteca,
      ),
    );
  }

  @override
  State<ModalVideoCompartido> createState() => _ModalVideoCompartidoState();
}

class _ModalVideoCompartidoState extends State<ModalVideoCompartido> {
  final ValueNotifier<ProgresoGuardadoCompartido?> _progresoNotifier =
      ValueNotifier<ProgresoGuardadoCompartido?>(null);
  TextEditingController? _controladorNombre;
  String? _errorNombre;
  String? _rutaSeleccionada;
  bool _guardando = false;
  bool _preparandoReproduccion = false;

  VideoCompartidoRecibido get _primerVideo => widget.lote.videos.first;

  @override
  void initState() {
    super.initState();
    if (widget.lote.esUnico) {
      _controladorNombre = TextEditingController(
        text: _primerVideo.nombreSinExtension,
      );
    }
  }

  @override
  void dispose() {
    _controladorNombre?.dispose();
    _progresoNotifier.dispose();
    super.dispose();
  }

  Future<void> _guardarEnCarpeta() async {
    final destino = _rutaSeleccionada;
    if (destino == null || destino.isEmpty || _guardando) return;

    String? nombrePersonalizado;
    if (widget.lote.esUnico) {
      final texto = _controladorNombre?.text.trim() ?? '';
      final error = ServicioGestorArchivos.validarNombre(texto);
      if (error != null) {
        setState(() => _errorNombre = error);
        return;
      }
      nombrePersonalizado = texto;
    }

    final tienePermiso = await DialogosGestorArchivos.verificarPermisoEscritura(
      context,
    );
    if (!mounted || !tienePermiso) return;

    unawaited(HapticFeedback.mediumImpact());
    setState(() => _guardando = true);

    final resultado = await ServicioCompartidoNativo.guardarLoteEnCarpeta(
      videos: widget.lote.videos,
      directorioDestino: destino,
      progresoNotifier: _progresoNotifier,
      nombrePersonalizadoUnico: nombrePersonalizado,
    );

    if (!mounted) return;
    setState(() => _guardando = false);

    if (resultado.exito) {
      unawaited(HapticFeedback.lightImpact());
      Navigator.of(context).pop(
        ResultadoModalCompartido(
          guardado: true,
          mensaje: resultado.mensaje,
          rutasGuardadas: resultado.rutasGuardadas,
        ),
      );
    } else if (resultado.cancelado) {
      DialogosGestorArchivos.mostrarAviso(context, resultado.mensaje);
    } else {
      DialogosGestorArchivos.mostrarAviso(
        context,
        resultado.mensaje,
        esError: true,
      );
    }
  }

  Future<void> _soloReproducir() async {
    if (_guardando || _preparandoReproduccion || !widget.lote.esUnico) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() => _preparandoReproduccion = true);

    final modelo = await ServicioCompartidoNativo.prepararParaReproducir(
      _primerVideo,
    );
    if (!mounted) return;

    if (modelo == null) {
      setState(() => _preparandoReproduccion = false);
      DialogosGestorArchivos.mostrarAviso(
        context,
        'No se pudo preparar el video para reproducir',
        esError: true,
      );
      return;
    }

    Navigator.of(context).pop(
      ResultadoModalCompartido(
        soloReproducir: true,
        videoTemporalParaReproducir: modelo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final insetsTeclado = MediaQuery.viewInsetsOf(context).bottom;
    final paddingInferior = MediaQuery.paddingOf(context).bottom;

    return PopScope(
      canPop: !_guardando,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _guardando) {
          unawaited(ServicioCompartidoNativo.cancelarGuardadoActivo());
        }
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: insetsTeclado),
        child: Container(
          decoration: const BoxDecoration(
            color: ColoresApp.fondoSecundario,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: ColoresApp.bordeElevado, width: 1),
            ),
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 18 + paddingInferior),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle superior
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: ColoresApp.bordeElevado,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Encabezado con vista previa 16:9
                _EncabezadoVideoCompartido(lote: widget.lote),
                const SizedBox(height: 16),

                // Campo para renombrar (cuando se comparte 1 video)
                if (widget.lote.esUnico && !_guardando) ...[
                  TextField(
                    controller: _controladorNombre,
                    style: const TextStyle(
                      color: ColoresApp.textoPrincipal,
                      fontSize: 14,
                    ),
                    onChanged: (v) {
                      if (_errorNombre != null) {
                        setState(
                          () => _errorNombre =
                              ServicioGestorArchivos.validarNombre(v),
                        );
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Nombre del video',
                      labelStyle: const TextStyle(
                        color: ColoresApp.textoSecundario,
                        fontSize: 13,
                      ),
                      suffixText: _primerVideo.extensionConPunto,
                      suffixStyle: const TextStyle(
                        color: ColoresApp.textoAtenuado,
                        fontWeight: FontWeight.w600,
                      ),
                      errorText: _errorNombre,
                      filled: true,
                      fillColor: ColoresApp.fondoTarjeta,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: ColoresApp.bordeSutil,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: ColoresApp.bordeSutil,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: ColoresApp.acentoPrimario,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Selector de carpeta destino O barra de progreso en vivo
                if (_guardando)
                  _PanelProgresoGuardado(
                    progresoNotifier: _progresoNotifier,
                    alCancelar: () {
                      unawaited(HapticFeedback.selectionClick());
                      unawaited(ServicioCompartidoNativo.cancelarGuardadoActivo());
                    },
                  )
                else ...[
                  SelectorCarpetaDestino(
                    carpetasBiblioteca: widget.carpetasBiblioteca,
                    rutaSeleccionada: _rutaSeleccionada,
                    alSeleccionar: (ruta) =>
                        setState(() => _rutaSeleccionada = ruta),
                    alturaLista: 215,
                  ),
                  const SizedBox(height: 16),

                  // Botones de acción
                  Row(
                    children: [
                      if (widget.lote.esUnico) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: ColoresApp.textoPrincipal,
                              side: const BorderSide(
                                color: ColoresApp.bordeElevado,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _preparandoReproduccion
                                ? null
                                : _soloReproducir,
                            icon: _preparandoReproduccion
                                ? const SizedBox.square(
                                    dimension: 15,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        ColoresApp.textoPrincipal,
                                      ),
                                    ),
                                  )
                                : const Icon(Icons.play_arrow_rounded, size: 19),
                            label: const Text(
                              'Solo ver',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        flex: 2,
                        child: EfectoPresionSuave(
                          escalaPresionado: 0.97,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: ColoresApp.acentoPrimario,
                              foregroundColor: ColoresApp.textoSobreAcento,
                              disabledBackgroundColor: ColoresApp.fondoTarjeta,
                              disabledForegroundColor: ColoresApp.textoAtenuado,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _rutaSeleccionada != null &&
                                    !_preparandoReproduccion
                                ? _guardarEnCarpeta
                                : null,
                            icon: const Icon(Icons.save_alt_rounded, size: 18),
                            label: Text(
                              _rutaSeleccionada != null
                                  ? 'Guardar en "${p.basename(_rutaSeleccionada!)}"'
                                  : 'Elige carpeta',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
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
      ),
    );
  }
}

class _EncabezadoVideoCompartido extends StatelessWidget {
  final LoteCompartidoRecibido lote;

  const _EncabezadoVideoCompartido({required this.lote});

  @override
  Widget build(BuildContext context) {
    final primero = lote.videos.first;
    final bytesMiniatura = primero.miniaturaBytes;

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: ColoresApp.fondoTarjeta,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: ColoresApp.bordeSutil),
      ),
      child: Row(
        children: [
          // Miniatura 16:9 con pastilla de duración o badge de lote
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 108,
              height: 61,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (bytesMiniatura != null)
                    Image.memory(
                      bytesMiniatura,
                      fit: BoxFit.cover,
                      cacheWidth: 260,
                      cacheHeight: 146,
                    )
                  else
                    ColoredBox(
                      color: ColoresApp.fondoTarjetaElevada,
                      child: Icon(
                        Icons.movie_rounded,
                        color: ColoresApp.acentoSecundario,
                        size: 28,
                      ),
                    ),
                  if (lote.esUnico && primero.duracionLegible.isNotEmpty)
                    Positioned(
                      right: 5,
                      bottom: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: ColoresApp.fondoPastillaTiempo,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          primero.duracionLegible,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                  else if (!lote.esUnico)
                    Positioned(
                      right: 5,
                      bottom: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: ColoresApp.acentoPrimario,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${lote.cantidad} videos',
                          style: TextStyle(
                            color: ColoresApp.textoSobreAcento,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.send_rounded,
                      size: 13,
                      color: ColoresApp.acentoSecundario,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        lote.esUnico
                            ? 'Video recibido'
                            : '${lote.cantidad} videos recibidos',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ColoresApp.acentoSecundario,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  lote.esUnico
                      ? primero.nombreSinExtension
                      : 'Listos para guardar en tu biblioteca',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ColoresApp.textoPrincipal,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  lote.esUnico
                      ? [
                          primero.tamanoLegible,
                          primero.extensionConPunto
                              .replaceFirst('.', '')
                              .toUpperCase(),
                        ].where((s) => s.isNotEmpty).join('  •  ')
                      : lote.tamanoTotalLegible.isNotEmpty
                      ? 'Peso total: ${lote.tamanoTotalLegible}'
                      : 'Sin duplicar en galería',
                  style: const TextStyle(
                    color: ColoresApp.textoSecundario,
                    fontSize: 11.5,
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

class _PanelProgresoGuardado extends StatelessWidget {
  final ValueNotifier<ProgresoGuardadoCompartido?> progresoNotifier;
  final VoidCallback alCancelar;

  const _PanelProgresoGuardado({
    required this.progresoNotifier,
    required this.alCancelar,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ValueListenableBuilder<ProgresoGuardadoCompartido?>(
        valueListenable: progresoNotifier,
        builder: (context, progreso, _) {
          final valorBarra = progreso != null && progreso.totalBytes > 0
              ? progreso.fraccionGlobal
              : null;
          final porcentaje = valorBarra != null
              ? '${(valorBarra * 100).round()}%'
              : '';
          final titulo = progreso == null
              ? 'Preparando guardado...'
              : progreso.totalVideos > 1
              ? 'Guardando video ${progreso.indiceActual} de ${progreso.totalVideos}'
              : 'Guardando video en tu carpeta...';

          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ColoresApp.fondoTarjeta,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: ColoresApp.acentoSecundario.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.downloading_rounded,
                      color: ColoresApp.acentoSecundario,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        titulo,
                        style: const TextStyle(
                          color: ColoresApp.textoPrincipal,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (porcentaje.isNotEmpty)
                      Text(
                        porcentaje,
                        style: TextStyle(
                          color: ColoresApp.acentoSecundario,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                  ],
                ),
                if (progreso != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    progreso.nombreActual,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ColoresApp.textoSecundario,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: valorBarra,
                    minHeight: 6,
                    backgroundColor: ColoresApp.barraFondo,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      ColoresApp.acentoPrimario,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        progreso?.progresoBytesLegible ?? 'Iniciando copia...',
                        style: const TextStyle(
                          color: ColoresApp.textoAtenuado,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: alCancelar,
                      style: TextButton.styleFrom(
                        foregroundColor: ColoresApp.acentoError,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: const Size(0, 32),
                      ),
                      child: const Text(
                        'Cancelar',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
