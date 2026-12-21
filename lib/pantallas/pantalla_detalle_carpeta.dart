import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import '../constantes/colores_app.dart';
import '../modelos/modelo_carpeta_video.dart';
import '../modelos/modelo_orden_videos.dart';
import '../modelos/modelo_video.dart';
import '../servicios/servicio_almacenamiento_video.dart';
import '../servicios/servicio_gestor_archivos.dart';
import '../servicios/servicio_preferencias.dart';
import '../widgets/barra_indice_alfabetico.dart';
import '../widgets/dialogos_gestor_archivos.dart';
import '../widgets/modal_orden_videos.dart';
import '../widgets/tarjeta_video.dart';
import 'pantalla_reproductor.dart';

/// Pantalla que muestra los videos contenidos dentro de una carpeta seleccionada.
class PantallaDetalleCarpeta extends StatefulWidget {
  final ModeloCarpetaVideo carpeta;

  const PantallaDetalleCarpeta({super.key, required this.carpeta});

  @override
  State<PantallaDetalleCarpeta> createState() => _PantallaDetalleCarpetaState();
}

class _PantallaDetalleCarpetaState extends State<PantallaDetalleCarpeta> {
  final ScrollController _scrollController = ScrollController();
  late CriterioOrdenVideos _criterioOrden;
  late List<ModeloVideo> _videosOrdenados;
  late String _rutaCarpetaActual;
  late String _nombreCarpetaActual;

  @override
  void initState() {
    super.initState();
    _rutaCarpetaActual = widget.carpeta.ruta;
    _nombreCarpetaActual = widget.carpeta.nombre;
    _criterioOrden = ServicioPreferencias.criterioOrdenNotifier.value;
    _videosOrdenados = OrdenadorVideos.videosOrdenados(
      widget.carpeta.videos,
      _criterioOrden,
    );
    ServicioPreferencias.criterioOrdenNotifier.addListener(
      _alCambiarCriterioGlobal,
    );
    ServicioGestorArchivos.versionArchivos.addListener(
      _alCambiarArchivosGlobal,
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    ServicioPreferencias.criterioOrdenNotifier.removeListener(
      _alCambiarCriterioGlobal,
    );
    ServicioGestorArchivos.versionArchivos.removeListener(
      _alCambiarArchivosGlobal,
    );
    super.dispose();
  }

  void _alCambiarArchivosGlobal() {
    if (!mounted) return;
    unawaited(_recargarCarpetaDesdeDisco());
  }

  Future<void> _recargarCarpetaDesdeDisco() async {
    final resultado =
        await ServicioAlmacenamientoVideo.explorarDirectorioJerarquico(
          _rutaCarpetaActual,
          criterioOrden: _criterioOrden,
        );
    if (!mounted) return;
    setState(() {
      _videosOrdenados = resultado.videosDirectos;
    });
  }

  Future<void> _renombrarCarpetaActual() async {
    final resultado = await DialogosGestorArchivos.mostrarRenombrarCarpeta(
      context,
      rutaCarpeta: _rutaCarpetaActual,
      nombreActual: _nombreCarpetaActual,
    );
    if (resultado != null &&
        resultado.exito &&
        resultado.rutaResultante != null &&
        mounted) {
      final nuevaRuta = resultado.rutaResultante!;
      setState(() {
        _rutaCarpetaActual = nuevaRuta;
        _nombreCarpetaActual = nuevaRuta.split(Platform.pathSeparator).last;
      });
      await _recargarCarpetaDesdeDisco();
    }
  }

  Future<void> _pegarEnEstaCarpeta() async {
    final resultado = await DialogosGestorArchivos.pegarEnCarpeta(
      context,
      rutaDestino: _rutaCarpetaActual,
    );
    if (resultado != null && resultado.exito && mounted) {
      await _recargarCarpetaDesdeDisco();
    }
  }

  void _alCambiarCriterioGlobal() {
    final nuevo = ServicioPreferencias.criterioOrdenNotifier.value;
    if (!mounted || nuevo == _criterioOrden) return;
    setState(() {
      _criterioOrden = nuevo;
      _videosOrdenados = OrdenadorVideos.videosOrdenados(
        _videosOrdenados,
        _criterioOrden,
      );
    });
  }

  Future<void> _mostrarModalOrden() async {
    final seleccionado = await ModalOrdenVideos.mostrar(
      context,
      criterioActual: _criterioOrden,
    );
    if (seleccionado != null && seleccionado != _criterioOrden) {
      if (mounted) {
        setState(() {
          _criterioOrden = seleccionado;
          _videosOrdenados = OrdenadorVideos.videosOrdenados(
            _videosOrdenados,
            _criterioOrden,
          );
        });
      }
      await ServicioPreferencias.guardarCriterioOrdenVideos(seleccionado);
    }
  }

  @override
  Widget build(BuildContext context) {
    final videos = _videosOrdenados;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _nombreCarpetaActual,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              '${videos.length} ${videos.length == 1 ? 'video' : 'videos'}',
              style: const TextStyle(
                fontSize: 12,
                color: ColoresApp.textoSecundario,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.drive_file_rename_outline_rounded),
            tooltip: 'Renombrar carpeta',
            onPressed: _renombrarCarpetaActual,
          ),
          IconButton(
            icon: const Icon(Icons.sort_rounded),
            tooltip: 'Ordenar (${_criterioOrden.etiqueta})',
            onPressed: _mostrarModalOrden,
          ),
        ],
      ),
      body: Column(
        children: [
          BarraPortapapelesArchivos(
            nombreDestino: _nombreCarpetaActual,
            alPegarAqui: _pegarEnEstaCarpeta,
          ),
          Expanded(
            child: EnvoltorioBarraIndiceAlfabetico(
              nombres: videos
                  .map((v) => v.nombreSinExtension)
                  .toList(growable: false),
              scrollController: _scrollController,
              ordenInverso: _criterioOrden == CriterioOrdenVideos.nombreDesc,
              calcularOffsetParaIndice: (idx) => 8.0 + (idx * 86.0),
              child: ListView.builder(
                controller: _scrollController,
                itemExtent: 86,
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                padding: const EdgeInsets.symmetric(vertical: 8),
                cacheExtent: 500,
                itemCount: videos.length,
                itemBuilder: (context, index) {
                  final video = videos[index];
                  return RepaintBoundary(
                    key: ValueKey(video.ruta),
                    child: TarjetaVideo(
                      video: video,
                      alPresionar: () async {
                        await PantallaReproductor.abrir(
                          context,
                          video,
                          listaReproduccion: videos,
                          indiceInicial: index,
                        );
                        if (mounted) {
                          await ServicioPreferencias.enriquecerVideosConProgreso(
                            videos,
                          );
                          setState(() {});
                        }
                      },
                      alAlternarFavorito: () {
                        if (mounted) setState(() {});
                      },
                      alReiniciarProgreso: () {
                        if (mounted) setState(() {});
                      },
                      alActualizar: () {
                        if (mounted) setState(() {});
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
