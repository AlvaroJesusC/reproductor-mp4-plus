import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../constantes/colores_app.dart';
import '../modelos/modelo_video.dart';
import '../servicios/servicio_gestor_archivos.dart';
import '../servicios/servicio_permisos.dart';
import 'micro_interacciones.dart';

/// Diálogos y acciones reutilizables para organizar archivos (renombrar carpetas
/// y videos, crear carpetas, cortar, copiar y pegar) con estética oscura OLED.
class DialogosGestorArchivos {
  DialogosGestorArchivos._();

  /// Verifica el permiso de escritura/gestión de archivos en Android antes de
  /// ejecutar operaciones que modifican el disco.
  static Future<bool> verificarPermisoEscritura(BuildContext context) async {
    if (await ServicioPermisos.tienePermisoGestionArchivos()) {
      return true;
    }
    if (!context.mounted) return false;

    final conceder = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ColoresApp.fondoTarjetaElevada,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: ColoresApp.bordeElevado, width: 1),
        ),
        title: Row(
          children: [
            Icon(
              Icons.folder_copy_rounded,
              color: ColoresApp.acentoPrimario,
              size: 22,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Permiso para organizar archivos',
                style: TextStyle(
                  color: ColoresApp.textoPrincipal,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: const Text(
          'Para renombrar carpetas y mover o copiar videos en el almacenamiento, Android requiere activar "Acceso a todos los archivos" para esta aplicación.',
          style: TextStyle(
            color: ColoresApp.textoSecundario,
            fontSize: 13.5,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: ColoresApp.textoSecundario),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ColoresApp.acentoPrimario,
              foregroundColor: ColoresApp.textoSobreAcento,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Conceder permiso',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (conceder != true) return false;
    final otorgado = await ServicioPermisos.solicitarPermisoGestionArchivos();
    if (!otorgado && context.mounted) {
      mostrarAviso(
        context,
        'No se otorgó permiso para modificar archivos',
        esError: true,
      );
    }
    return otorgado;
  }

  /// Abre el diálogo para renombrar una carpeta y devuelve el resultado si se aplicó.
  static Future<ResultadoOperacionArchivo?> mostrarRenombrarCarpeta(
    BuildContext context, {
    required String rutaCarpeta,
    required String nombreActual,
  }) async {
    if (!await verificarPermisoEscritura(context)) return null;
    if (!context.mounted) return null;

    final nuevoNombre = await _mostrarDialogoNombre(
      context,
      titulo: 'Renombrar carpeta',
      etiquetaCampo: 'Nombre de la carpeta',
      valorInicial: nombreActual,
      icono: Icons.drive_file_rename_outline_rounded,
      textoConfirmar: 'Renombrar',
    );
    if (nuevoNombre == null || !context.mounted) return null;

    final resultado = await ServicioGestorArchivos.renombrarCarpeta(
      rutaActual: rutaCarpeta,
      nuevoNombre: nuevoNombre,
    );
    if (context.mounted) {
      mostrarAviso(context, resultado.mensaje, esError: !resultado.exito);
    }
    return resultado;
  }

  /// Abre el diálogo para renombrar un video preservando su extensión original.
  static Future<ResultadoOperacionArchivo?> mostrarRenombrarVideo(
    BuildContext context, {
    required ModeloVideo video,
  }) async {
    if (!await verificarPermisoEscritura(context)) return null;
    if (!context.mounted) return null;

    final extension = p.extension(video.ruta);
    final nuevoNombre = await _mostrarDialogoNombre(
      context,
      titulo: 'Renombrar video',
      etiquetaCampo: 'Nombre del video',
      valorInicial: video.nombreSinExtension,
      icono: Icons.edit_rounded,
      textoConfirmar: 'Renombrar',
      sufijoFijo: extension.isNotEmpty ? extension : null,
    );
    if (nuevoNombre == null || !context.mounted) return null;

    final resultado = await ServicioGestorArchivos.renombrarVideo(
      rutaActual: video.ruta,
      nuevoNombreSinExtension: nuevoNombre,
    );
    if (context.mounted) {
      mostrarAviso(context, resultado.mensaje, esError: !resultado.exito);
    }
    return resultado;
  }

  /// Abre el diálogo para crear una subcarpeta dentro de [directorioPadre].
  static Future<ResultadoOperacionArchivo?> mostrarCrearCarpeta(
    BuildContext context, {
    required String directorioPadre,
  }) async {
    if (!await verificarPermisoEscritura(context)) return null;
    if (!context.mounted) return null;

    final nombre = await _mostrarDialogoNombre(
      context,
      titulo: 'Nueva carpeta',
      etiquetaCampo: 'Nombre de la carpeta',
      valorInicial: '',
      icono: Icons.create_new_folder_rounded,
      textoConfirmar: 'Crear',
    );
    if (nombre == null || !context.mounted) return null;

    final resultado = await ServicioGestorArchivos.crearCarpeta(
      directorioPadre: directorioPadre,
      nombreCarpeta: nombre,
    );
    if (context.mounted) {
      mostrarAviso(context, resultado.mensaje, esError: !resultado.exito);
    }
    return resultado;
  }

  /// Pega los videos en portapapeles dentro de [rutaDestino], mostrando un
  /// indicador compacto mientras se mueven o copian archivos grandes.
  static Future<ResultadoOperacionArchivo?> pegarEnCarpeta(
    BuildContext context, {
    required String rutaDestino,
  }) async {
    final portapapeles = ServicioGestorArchivos.portapapelesNotifier.value;
    if (portapapeles == null || portapapeles.estaVacio) return null;
    if (!await verificarPermisoEscritura(context)) return null;
    if (!context.mounted) return null;

    final esCortar = portapapeles.operacion.esCortar;
    final navigator = Navigator.of(context, rootNavigator: true);
    var dialogoAbierto = true;

    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PopScope(
          canPop: false,
          child: AlertDialog(
            backgroundColor: ColoresApp.fondoTarjetaElevada,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: ColoresApp.bordeElevado, width: 1),
            ),
            content: Row(
              children: [
                SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      ColoresApp.acentoPrimario,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    esCortar
                        ? 'Moviendo ${portapapeles.cantidad == 1 ? 'video' : '${portapapeles.cantidad} videos'}...'
                        : 'Copiando ${portapapeles.cantidad == 1 ? 'video' : '${portapapeles.cantidad} videos'}...',
                    style: const TextStyle(
                      color: ColoresApp.textoPrincipal,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ).whenComplete(() {
        dialogoAbierto = false;
      }),
    );

    final resultado = await ServicioGestorArchivos.pegarPortapapelesEn(
      rutaDestino,
    );

    if (dialogoAbierto && navigator.canPop()) {
      navigator.pop();
    }

    if (context.mounted) {
      unawaited(HapticFeedback.selectionClick());
      mostrarAviso(context, resultado.mensaje, esError: !resultado.exito);
    }
    return resultado;
  }

  /// Muestra un SnackBar coherente con el tema oscuro de la app.
  static void mostrarAviso(
    BuildContext context,
    String mensaje, {
    bool esError = false,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                esError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: esError ? ColoresApp.acentoError : ColoresApp.acentoVerde,
                size: 19,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  mensaje,
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                ),
              ),
            ],
          ),
          duration: Duration(seconds: esError ? 3 : 2),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: ColoresApp.bordeSutil, width: 1),
          ),
          backgroundColor: ColoresApp.fondoTarjeta,
        ),
      );
  }

  static Future<String?> _mostrarDialogoNombre(
    BuildContext context, {
    required String titulo,
    required String etiquetaCampo,
    required String valorInicial,
    required IconData icono,
    required String textoConfirmar,
    String? sufijoFijo,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => _DialogoEntradaNombre(
        titulo: titulo,
        etiquetaCampo: etiquetaCampo,
        valorInicial: valorInicial,
        icono: icono,
        textoConfirmar: textoConfirmar,
        sufijoFijo: sufijoFijo,
      ),
    );
  }
}

class _DialogoEntradaNombre extends StatefulWidget {
  final String titulo;
  final String etiquetaCampo;
  final String valorInicial;
  final IconData icono;
  final String textoConfirmar;
  final String? sufijoFijo;

  const _DialogoEntradaNombre({
    required this.titulo,
    required this.etiquetaCampo,
    required this.valorInicial,
    required this.icono,
    required this.textoConfirmar,
    this.sufijoFijo,
  });

  @override
  State<_DialogoEntradaNombre> createState() => _DialogoEntradaNombreState();
}

class _DialogoEntradaNombreState extends State<_DialogoEntradaNombre> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controlador;
  late final FocusNode _foco;

  @override
  void initState() {
    super.initState();
    _controlador = TextEditingController(text: widget.valorInicial);
    _foco = FocusNode();
    if (widget.valorInicial.isNotEmpty) {
      _controlador.selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.valorInicial.length,
      );
    }
  }

  @override
  void dispose() {
    _controlador.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _confirmar() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_controlador.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: ColoresApp.fondoTarjetaElevada,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: ColoresApp.bordeElevado, width: 1),
      ),
      title: Row(
        children: [
          Icon(widget.icono, color: ColoresApp.acentoPrimario, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.titulo,
              style: const TextStyle(
                color: ColoresApp.textoPrincipal,
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: TextFormField(
          controller: _controlador,
          focusNode: _foco,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _confirmar(),
          style: const TextStyle(
            color: ColoresApp.textoPrincipal,
            fontSize: 14.5,
          ),
          validator: (valor) => ServicioGestorArchivos.validarNombre(valor ?? ''),
          decoration: InputDecoration(
            labelText: widget.etiquetaCampo,
            labelStyle: const TextStyle(color: ColoresApp.textoSecundario),
            suffixText: widget.sufijoFijo,
            suffixStyle: const TextStyle(
              color: ColoresApp.textoSecundario,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
            filled: true,
            fillColor: ColoresApp.fondoPrincipal,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: ColoresApp.bordeSutil),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: ColoresApp.bordeSutil),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: ColoresApp.acentoPrimario,
                width: 1.4,
              ),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancelar',
            style: TextStyle(color: ColoresApp.textoSecundario),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: ColoresApp.acentoPrimario,
            foregroundColor: ColoresApp.textoSobreAcento,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _confirmar,
          child: Text(
            widget.textoConfirmar,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// Barra contextual compacta que aparece solo cuando hay videos cortados o
/// copiados en el portapapeles, permitiendo pegar aquí o ir a Carpetas.
class BarraPortapapelesArchivos extends StatelessWidget {
  final VoidCallback? alPegarAqui;
  final VoidCallback? alIrACarpetas;
  final String? nombreDestino;

  const BarraPortapapelesArchivos({
    super.key,
    this.alPegarAqui,
    this.alIrACarpetas,
    this.nombreDestino,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ValueListenableBuilder<PortapapelesArchivos?>(
        valueListenable: ServicioGestorArchivos.portapapelesNotifier,
        builder: (context, portapapeles, _) {
          if (portapapeles == null || portapapeles.estaVacio) {
            return const SizedBox.shrink();
          }

          final esCortar = portapapeles.operacion.esCortar;
          final colorAccion = esCortar
              ? ColoresApp.acentoAmbar
              : ColoresApp.acentoSecundario;

          return AnimatedSize(
            duration: duracionAnimacionSegura(
              context,
              const Duration(milliseconds: 160),
            ),
            curve: Curves.easeOutCubic,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: ColoresApp.fondoTarjetaElevada,
                border: Border(
                  bottom: BorderSide(
                    color: colorAccion.withValues(alpha: 0.45),
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: colorAccion.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      esCortar
                          ? Icons.content_cut_rounded
                          : Icons.content_copy_rounded,
                      color: colorAccion,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          portapapeles.descripcionCorta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ColoresApp.textoPrincipal,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          alPegarAqui != null
                              ? (nombreDestino != null && nombreDestino!.isNotEmpty
                                    ? 'Listo para pegar en "$nombreDestino"'
                                    : 'Listo para pegar en esta carpeta')
                              : 'Abre una carpeta destino para pegar',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ColoresApp.textoSecundario,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (alPegarAqui != null)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ColoresApp.acentoPrimario,
                        foregroundColor: ColoresApp.textoSobreAcento,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        minimumSize: const Size(0, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                      icon: const Icon(Icons.content_paste_rounded, size: 16),
                      label: const Text(
                        'Pegar aquí',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: alPegarAqui,
                    )
                  else if (alIrACarpetas != null)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ColoresApp.acentoSecundario,
                        side: BorderSide(color: ColoresApp.bordeAcento),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        minimumSize: const Size(0, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                      icon: const Icon(Icons.folder_open_rounded, size: 15),
                      label: const Text(
                        'Carpetas',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: alIrACarpetas,
                    ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: ColoresApp.textoSecundario,
                      size: 19,
                    ),
                    tooltip: 'Cancelar',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      unawaited(HapticFeedback.selectionClick());
                      ServicioGestorArchivos.limpiarPortapapeles();
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Barra contextual de selección múltiple de videos para cortar o copiar en lote.
class BarraSeleccionVideos extends StatelessWidget {
  final int cantidadSeleccionada;
  final int totalDisponibles;
  final VoidCallback alCortar;
  final VoidCallback alCopiar;
  final VoidCallback alAlternarSeleccionarTodos;
  final VoidCallback alCancelar;

  const BarraSeleccionVideos({
    super.key,
    required this.cantidadSeleccionada,
    required this.totalDisponibles,
    required this.alCortar,
    required this.alCopiar,
    required this.alAlternarSeleccionarTodos,
    required this.alCancelar,
  });

  @override
  Widget build(BuildContext context) {
    final todosSeleccionados =
        totalDisponibles > 0 && cantidadSeleccionada >= totalDisponibles;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: ColoresApp.fondoTarjetaElevada,
        border: Border(
          bottom: BorderSide(color: ColoresApp.bordeAcento, width: 1),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(
              Icons.close_rounded,
              color: ColoresApp.textoPrincipal,
              size: 20,
            ),
            tooltip: 'Salir de selección',
            visualDensity: VisualDensity.compact,
            onPressed: alCancelar,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              '$cantidadSeleccionada ${cantidadSeleccionada == 1 ? 'seleccionado' : 'seleccionados'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: ColoresApp.textoPrincipal,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              todosSeleccionados
                  ? Icons.deselect_rounded
                  : Icons.select_all_rounded,
              color: ColoresApp.textoSecundario,
              size: 20,
            ),
            tooltip: todosSeleccionados
                ? 'Deseleccionar todos'
                : 'Seleccionar todos',
            visualDensity: VisualDensity.compact,
            onPressed: alAlternarSeleccionarTodos,
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: ColoresApp.acentoAmbar,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 34),
            ),
            icon: const Icon(Icons.content_cut_rounded, size: 17),
            label: const Text(
              'Cortar',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            onPressed: cantidadSeleccionada > 0 ? alCortar : null,
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: ColoresApp.acentoSecundario,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 34),
            ),
            icon: const Icon(Icons.content_copy_rounded, size: 17),
            label: const Text(
              'Copiar',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            onPressed: cantidadSeleccionada > 0 ? alCopiar : null,
          ),
        ],
      ),
    );
  }
}
