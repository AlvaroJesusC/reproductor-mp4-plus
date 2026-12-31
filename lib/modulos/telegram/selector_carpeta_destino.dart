import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../constantes/colores_app.dart';
import '../../modelos/modelo_carpeta_video.dart';
import '../../servicios/servicio_gestor_archivos.dart';
import '../../servicios/servicio_preferencias.dart';
import '../../widgets/dialogos_gestor_archivos.dart';
import '../../widgets/micro_interacciones.dart';
import 'servicio_bandeja_telegram.dart';

/// Opción ligera de carpeta destino para el selector rápido.
@immutable
class OpcionCarpetaDestino {
  final String ruta;
  final String nombre;
  final String rutaCorta;
  final int cantidadVideos;
  final bool esReciente;

  const OpcionCarpetaDestino({
    required this.ruta,
    required this.nombre,
    required this.rutaCorta,
    this.cantidadVideos = 0,
    this.esReciente = false,
  });

  static String formatearRutaCorta(String ruta) {
    final norm = ruta.replaceAll('\\', '/');
    const prefijo = '/storage/emulated/0/';
    if (norm.startsWith(prefijo)) {
      return norm.substring(prefijo.length);
    }
    return norm;
  }
}

/// Selector reutilizable de carpeta destino con chips de acceso rápido (recientes),
/// buscador instantáneo, creación de carpeta inline y explorador del sistema.
class SelectorCarpetaDestino extends StatefulWidget {
  final List<ModeloCarpetaVideo> carpetasBiblioteca;
  final String? rutaSeleccionada;
  final ValueChanged<String> alSeleccionar;
  final bool ocultarCarpetasTelegram;
  final double alturaLista;

  const SelectorCarpetaDestino({
    super.key,
    required this.carpetasBiblioteca,
    required this.rutaSeleccionada,
    required this.alSeleccionar,
    this.ocultarCarpetasTelegram = true,
    this.alturaLista = 230,
  });

  @override
  State<SelectorCarpetaDestino> createState() => _SelectorCarpetaDestinoState();
}

class _SelectorCarpetaDestinoState extends State<SelectorCarpetaDestino> {
  final TextEditingController _controladorBusqueda = TextEditingController();
  List<String> _carpetasRecientes = const [];
  final List<OpcionCarpetaDestino> _carpetasExtra = [];
  String _consulta = '';
  String? _carpetaRaizPersonalizada;

  @override
  void initState() {
    super.initState();
    unawaited(_cargarMetadatosIniciales());
  }

  @override
  void dispose() {
    _controladorBusqueda.dispose();
    super.dispose();
  }

  Future<void> _cargarMetadatosIniciales() async {
    final resultados = await Future.wait<Object?>([
      ServicioBandejaTelegram.obtenerCarpetasRecientesDestino(),
      ServicioPreferencias.obtenerCarpetaRaizPersonalizada(),
    ]);
    if (!mounted) return;
    final recientes = resultados[0] as List<String>;
    final raiz = resultados[1] as String?;

    setState(() {
      _carpetasRecientes = recientes;
      _carpetaRaizPersonalizada = raiz;
    });

    // Autoseleccionar la carpeta más reciente (o Movies) si aún no hay selección
    if (widget.rutaSeleccionada == null) {
      final opciones = _construirListaOpciones();
      if (recientes.isNotEmpty) {
        widget.alSeleccionar(recientes.first);
      } else if (opciones.isNotEmpty) {
        widget.alSeleccionar(opciones.first.ruta);
      }
    }
  }

  List<OpcionCarpetaDestino> _construirListaOpciones() {
    final mapa = <String, OpcionCarpetaDestino>{};
    final recientesSet = _carpetasRecientes.toSet();

    for (final extra in _carpetasExtra) {
      mapa[extra.ruta] = extra;
    }

    for (final rutaReciente in _carpetasRecientes) {
      if (widget.ocultarCarpetasTelegram &&
          ServicioBandejaTelegram.esRutaDeTelegram(rutaReciente)) {
        continue;
      }
      mapa.putIfAbsent(
        rutaReciente,
        () => OpcionCarpetaDestino(
          ruta: rutaReciente,
          nombre: p.basename(rutaReciente),
          rutaCorta: OpcionCarpetaDestino.formatearRutaCorta(rutaReciente),
          esReciente: true,
        ),
      );
    }

    for (final carpeta in widget.carpetasBiblioteca) {
      if (widget.ocultarCarpetasTelegram &&
          ServicioBandejaTelegram.esRutaDeTelegram(carpeta.ruta)) {
        continue;
      }
      mapa[carpeta.ruta] = OpcionCarpetaDestino(
        ruta: carpeta.ruta,
        nombre: carpeta.nombre,
        rutaCorta: OpcionCarpetaDestino.formatearRutaCorta(carpeta.ruta),
        cantidadVideos: carpeta.totalVideosMostrar,
        esReciente: recientesSet.contains(carpeta.ruta),
      );
    }

    // Asegurar al menos Movies como fallback si la biblioteca aún está vacía
    const moviesDefault = '/storage/emulated/0/Movies';
    if (mapa.isEmpty && Platform.isAndroid) {
      mapa[moviesDefault] = const OpcionCarpetaDestino(
        ruta: moviesDefault,
        nombre: 'Movies',
        rutaCorta: 'Movies',
      );
    }

    final lista = mapa.values.toList();
    lista.sort((a, b) {
      if (a.esReciente != b.esReciente) return a.esReciente ? -1 : 1;
      return a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase());
    });
    return lista;
  }

  Future<void> _crearNuevaCarpeta() async {
    final padreBase = _resolverDirectorioPadreParaNuevaCarpeta();
    final resultado = await DialogosGestorArchivos.mostrarCrearCarpeta(
      context,
      directorioPadre: padreBase,
    );
    if (!mounted || resultado == null || !resultado.exito) return;
    final nuevaRuta = resultado.rutaResultante;
    if (nuevaRuta == null || nuevaRuta.isEmpty) return;

    setState(() {
      _carpetasExtra.insert(
        0,
        OpcionCarpetaDestino(
          ruta: nuevaRuta,
          nombre: p.basename(nuevaRuta),
          rutaCorta: OpcionCarpetaDestino.formatearRutaCorta(nuevaRuta),
          esReciente: true,
        ),
      );
    });
    unawaited(HapticFeedback.mediumImpact());
    widget.alSeleccionar(nuevaRuta);
  }

  Future<void> _elegirCarpetaSistema() async {
    try {
      final ruta = await FilePicker.platform.getDirectoryPath();
      if (!mounted || ruta == null || ruta.isEmpty) return;
      setState(() {
        _carpetasExtra.removeWhere((c) => c.ruta == ruta);
        _carpetasExtra.insert(
          0,
          OpcionCarpetaDestino(
            ruta: ruta,
            nombre: p.basename(ruta),
            rutaCorta: OpcionCarpetaDestino.formatearRutaCorta(ruta),
            esReciente: true,
          ),
        );
      });
      unawaited(HapticFeedback.selectionClick());
      widget.alSeleccionar(ruta);
    } catch (_) {}
  }

  String _resolverDirectorioPadreParaNuevaCarpeta() {
    final raiz = _carpetaRaizPersonalizada;
    if (raiz != null && raiz.isNotEmpty && Directory(raiz).existsSync()) {
      return raiz;
    }
    const movies = '/storage/emulated/0/Movies';
    if (Directory(movies).existsSync()) return movies;
    const download = '/storage/emulated/0/Download';
    if (Directory(download).existsSync()) return download;
    return '/storage/emulated/0';
  }

  @override
  Widget build(BuildContext context) {
    final todas = _construirListaOpciones();
    final accesosRapidos = todas.take(6).toList(growable: false);
    final consultaNorm = _consulta.trim().toLowerCase();
    final filtradas = consultaNorm.isEmpty
        ? todas
        : todas
              .where(
                (c) =>
                    c.nombre.toLowerCase().contains(consultaNorm) ||
                    c.rutaCorta.toLowerCase().contains(consultaNorm),
              )
              .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Encabezado + acciones rápidas de carpeta
        Row(
          children: [
            const Expanded(
              child: Text(
                'Carpeta destino',
                style: TextStyle(
                  color: ColoresApp.textoPrincipal,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: ColoresApp.acentoSecundario,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: _crearNuevaCarpeta,
              icon: const Icon(Icons.create_new_folder_rounded, size: 16),
              label: const Text(
                'Nueva',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 2),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: ColoresApp.textoSecundario,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: _elegirCarpetaSistema,
              icon: const Icon(Icons.folder_open_rounded, size: 16),
              label: const Text(
                'Explorar',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),

        // Chips de acceso rápido (1 toque)
        if (accesosRapidos.isNotEmpty) ...[
          const SizedBox(height: 6),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: accesosRapidos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final opcion = accesosRapidos[index];
                final seleccionada = widget.rutaSeleccionada == opcion.ruta;
                return _ChipCarpetaRapida(
                  opcion: opcion,
                  seleccionada: seleccionada,
                  alPresionar: () {
                    unawaited(HapticFeedback.selectionClick());
                    widget.alSeleccionar(opcion.ruta);
                  },
                );
              },
            ),
          ),
        ],

        // Buscador si hay varias carpetas
        if (todas.length > 5) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _controladorBusqueda,
            onChanged: (v) => setState(() => _consulta = v),
            style: const TextStyle(
              color: ColoresApp.textoPrincipal,
              fontSize: 13.5,
            ),
            decoration: InputDecoration(
              hintText: 'Filtrar carpetas...',
              hintStyle: const TextStyle(
                color: ColoresApp.textoAtenuado,
                fontSize: 13,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: ColoresApp.textoSecundario,
                size: 18,
              ),
              suffixIcon: _consulta.isNotEmpty
                  ? IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: ColoresApp.textoSecundario,
                        size: 16,
                      ),
                      onPressed: () {
                        _controladorBusqueda.clear();
                        setState(() => _consulta = '');
                      },
                    )
                  : null,
              isDense: true,
              filled: true,
              fillColor: ColoresApp.fondoTarjeta,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 9,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: const BorderSide(color: ColoresApp.bordeSutil),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: const BorderSide(color: ColoresApp.bordeSutil),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide(color: ColoresApp.acentoPrimario),
              ),
            ),
          ),
        ],

        const SizedBox(height: 8),

        // Lista perezosa de carpetas disponibles
        Container(
          height: widget.alturaLista,
          decoration: BoxDecoration(
            color: ColoresApp.fondoTarjeta.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: ColoresApp.bordeSutil, width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: filtradas.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No se encontraron carpetas con ese nombre',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ColoresApp.textoSecundario,
                        fontSize: 13,
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: filtradas.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 1,
                    indent: 56,
                    color: ColoresApp.bordeSutil,
                  ),
                  itemBuilder: (context, index) {
                    final opcion = filtradas[index];
                    final seleccionada = widget.rutaSeleccionada == opcion.ruta;
                    return _FilaCarpetaDestino(
                      opcion: opcion,
                      seleccionada: seleccionada,
                      alPresionar: () {
                        unawaited(HapticFeedback.selectionClick());
                        widget.alSeleccionar(opcion.ruta);
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ChipCarpetaRapida extends StatelessWidget {
  final OpcionCarpetaDestino opcion;
  final bool seleccionada;
  final VoidCallback alPresionar;

  const _ChipCarpetaRapida({
    required this.opcion,
    required this.seleccionada,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: seleccionada
          ? ColoresApp.acentoPrimario.withValues(alpha: 0.22)
          : ColoresApp.fondoTarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: seleccionada
              ? ColoresApp.acentoSecundario
              : ColoresApp.bordeSutil,
          width: seleccionada ? 1.2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alPresionar,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                opcion.esReciente
                    ? Icons.history_rounded
                    : Icons.folder_rounded,
                size: 14,
                color: seleccionada
                    ? ColoresApp.acentoSecundario
                    : ColoresApp.textoSecundario,
              ),
              const SizedBox(width: 5),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Text(
                  opcion.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: seleccionada
                        ? ColoresApp.textoPrincipal
                        : ColoresApp.textoSecundario,
                    fontSize: 12.5,
                    fontWeight: seleccionada
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilaCarpetaDestino extends StatelessWidget {
  final OpcionCarpetaDestino opcion;
  final bool seleccionada;
  final VoidCallback alPresionar;

  const _FilaCarpetaDestino({
    required this.opcion,
    required this.seleccionada,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: seleccionada
          ? ColoresApp.acentoPrimario.withValues(alpha: 0.14)
          : Colors.transparent,
      child: InkWell(
        onTap: alPresionar,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: seleccionada
                      ? ColoresApp.acentoPrimario.withValues(alpha: 0.24)
                      : ColoresApp.fondoTarjetaElevada,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: seleccionada
                        ? ColoresApp.acentoSecundario.withValues(alpha: 0.5)
                        : ColoresApp.bordeSutil,
                  ),
                ),
                child: Icon(
                  opcion.esReciente
                      ? Icons.folder_special_rounded
                      : Icons.folder_rounded,
                  size: 18,
                  color: seleccionada
                      ? ColoresApp.acentoSecundario
                      : ColoresApp.textoSecundario,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      opcion.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ColoresApp.textoPrincipal,
                        fontSize: 13.5,
                        fontWeight: seleccionada
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      opcion.rutaCorta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ColoresApp.textoAtenuado,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (opcion.cantidadVideos > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: ColoresApp.fondoSecundario,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: ColoresApp.bordeSutil),
                  ),
                  child: Text(
                    '${opcion.cantidadVideos}',
                    style: const TextStyle(
                      color: ColoresApp.textoSecundario,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Icon(
                seleccionada
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: seleccionada
                    ? ColoresApp.acentoSecundario
                    : ColoresApp.textoAtenuado,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Resultado de confirmar el modal de mover videos desde la Bandeja de Telegram.
typedef SeleccionMoverDestino = ({
  String rutaDestino,
  String? nuevoNombreSinExtension,
});

/// Hoja modal inferior para elegir la carpeta destino (y opcionalmente renombrar)
/// al mover uno o varios videos desde la Bandeja de Telegram.
class ModalSeleccionarCarpetaDestino extends StatefulWidget {
  final String titulo;
  final String subtitulo;
  final List<ModeloCarpetaVideo> carpetasBiblioteca;
  final String? nombreInicialUnico;
  final String? extensionUnico;

  const ModalSeleccionarCarpetaDestino({
    super.key,
    required this.titulo,
    required this.subtitulo,
    required this.carpetasBiblioteca,
    this.nombreInicialUnico,
    this.extensionUnico,
  });

  static Future<SeleccionMoverDestino?> mostrar(
    BuildContext context, {
    required String titulo,
    required String subtitulo,
    required List<ModeloCarpetaVideo> carpetasBiblioteca,
    String? nombreInicialUnico,
    String? extensionUnico,
  }) {
    return showModalBottomSheet<SeleccionMoverDestino>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ModalSeleccionarCarpetaDestino(
        titulo: titulo,
        subtitulo: subtitulo,
        carpetasBiblioteca: carpetasBiblioteca,
        nombreInicialUnico: nombreInicialUnico,
        extensionUnico: extensionUnico,
      ),
    );
  }

  @override
  State<ModalSeleccionarCarpetaDestino> createState() =>
      _ModalSeleccionarCarpetaDestinoState();
}

class _ModalSeleccionarCarpetaDestinoState
    extends State<ModalSeleccionarCarpetaDestino> {
  String? _rutaSeleccionada;
  TextEditingController? _controladorNombre;
  String? _errorNombre;

  bool get _permiteRenombrar => widget.nombreInicialUnico != null;

  @override
  void initState() {
    super.initState();
    if (_permiteRenombrar) {
      _controladorNombre = TextEditingController(
        text: widget.nombreInicialUnico,
      );
    }
  }

  @override
  void dispose() {
    _controladorNombre?.dispose();
    super.dispose();
  }

  void _confirmar() {
    final destino = _rutaSeleccionada;
    if (destino == null || destino.isEmpty) return;

    String? nuevoNombre;
    if (_permiteRenombrar) {
      final texto = _controladorNombre?.text.trim() ?? '';
      final error = ServicioGestorArchivos.validarNombre(texto);
      if (error != null) {
        setState(() => _errorNombre = error);
        return;
      }
      if (texto != widget.nombreInicialUnico) {
        nuevoNombre = texto;
      }
    }

    unawaited(HapticFeedback.mediumImpact());
    Navigator.of(context).pop((
      rutaDestino: destino,
      nuevoNombreSinExtension: nuevoNombre,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final insetsTeclado = MediaQuery.viewInsetsOf(context).bottom;
    final paddingInferior = MediaQuery.paddingOf(context).bottom;

    return Padding(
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
          padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + paddingInferior),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ColoresApp.bordeElevado,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: ColoresApp.acentoPrimario.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: ColoresApp.acentoSecundario.withValues(
                          alpha: 0.35,
                        ),
                      ),
                    ),
                    child: Icon(
                      Icons.drive_file_move_rounded,
                      color: ColoresApp.acentoSecundario,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.titulo,
                          style: const TextStyle(
                            color: ColoresApp.textoPrincipal,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitulo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ColoresApp.textoSecundario,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_permiteRenombrar) ...[
                const SizedBox(height: 16),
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
                    labelText: 'Nombre del archivo (opcional)',
                    labelStyle: const TextStyle(
                      color: ColoresApp.textoSecundario,
                      fontSize: 13,
                    ),
                    suffixText: widget.extensionUnico,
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
                      borderSide: BorderSide(color: ColoresApp.acentoPrimario),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SelectorCarpetaDestino(
                carpetasBiblioteca: widget.carpetasBiblioteca,
                rutaSeleccionada: _rutaSeleccionada,
                alSeleccionar: (ruta) => setState(() => _rutaSeleccionada = ruta),
                alturaLista: 220,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ColoresApp.textoSecundario,
                        side: const BorderSide(color: ColoresApp.bordeElevado),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 10),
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
                        onPressed: _rutaSeleccionada != null ? _confirmar : null,
                        icon: const Icon(Icons.drive_file_move_rounded, size: 18),
                        label: Text(
                          _rutaSeleccionada != null
                              ? 'Mover a "${p.basename(_rutaSeleccionada!)}"'
                              : 'Elige una carpeta',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
