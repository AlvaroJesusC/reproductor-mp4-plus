import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constantes/colores_app.dart';
import '../modelos/modelo_carpeta_video.dart';
import '../servicios/servicio_gestor_archivos.dart';

/// Elemento de lista estilizado para carpetas con estética de colecciones multimedia,
/// barra de progreso discreta y cero capas `Clip.antiAlias` para 144Hz limpios.
class TarjetaCarpeta extends StatelessWidget {
  final ModeloCarpetaVideo carpeta;
  final VoidCallback alPresionar;
  final VoidCallback? alReproducirTodo;
  final VoidCallback? alRenombrar;
  final VoidCallback? alPegarAqui;

  const TarjetaCarpeta({
    super.key,
    required this.carpeta,
    required this.alPresionar,
    this.alReproducirTodo,
    this.alRenombrar,
    this.alPegarAqui,
  });

  String _construirTextoResumen({int completados = 0}) {
    final String base;
    if (carpeta.cantidadSubcarpetas > 0 && carpeta.totalVideosMostrar > 0) {
      final subStr = carpeta.cantidadSubcarpetas == 1
          ? '1 carpeta'
          : '${carpeta.cantidadSubcarpetas} carpetas';
      final vidStr = carpeta.totalVideosMostrar == 1
          ? '1 video'
          : '${carpeta.totalVideosMostrar} videos';
      base = '$subStr  •  $vidStr';
    } else if (carpeta.cantidadSubcarpetas > 0) {
      base = carpeta.cantidadSubcarpetas == 1
          ? '1 subcarpeta'
          : '${carpeta.cantidadSubcarpetas} subcarpetas';
    } else if (carpeta.totalVideosMostrar > 0) {
      base = carpeta.totalVideosMostrar == 1
          ? '1 video'
          : '${carpeta.totalVideosMostrar} videos';
    } else {
      base = 'Sin contenido multimedia';
    }

    if (completados > 0 && carpeta.videos.isNotEmpty) {
      return '$base  •  $completados/${carpeta.videos.length} vistos';
    }
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final totalConDatos = carpeta.videos.length;
    int completados = 0;
    double sumaProgreso = 0.0;
    if (totalConDatos > 0) {
      for (final v in carpeta.videos) {
        if (v.estaCompletado) {
          completados++;
          sumaProgreso += 1.0;
        } else if (v.tieneProgreso) {
          sumaProgreso += v.porcentajeVisto;
        }
      }
    }
    final progresoCarpeta = totalConDatos > 0
        ? (sumaProgreso / totalConDatos).clamp(0.0, 1.0)
        : 0.0;
    final carpetaCompleta = totalConDatos > 0 && completados == totalConDatos;
    final mostrarBarraProgreso = progresoCarpeta > 0.0;
    final resumen = _construirTextoResumen(completados: completados);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3.5),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ColoresApp.fondoTarjeta,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ColoresApp.bordeSutil, width: 0.9),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: alPresionar,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 4, 9),
            child: Row(
              children: [
                // Icono de carpeta con acento Ámbar Dorado sobre oscuro azulino
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: carpetaCompleta
                          ? [
                              ColoresApp.acentoVerde.withValues(alpha: 0.22),
                              ColoresApp.fondoTarjetaElevada,
                            ]
                          : [
                              ColoresApp.acentoPrimario.withValues(alpha: 0.20),
                              ColoresApp.fondoTarjetaElevada,
                            ],
                    ),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: carpetaCompleta
                          ? ColoresApp.acentoVerde.withValues(alpha: 0.42)
                          : ColoresApp.acentoPrimario.withValues(alpha: 0.36),
                      width: 1,
                    ),
                  ),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(
                      carpetaCompleta
                          ? Icons.folder_special_rounded
                          : Icons.folder_rounded,
                      color: carpetaCompleta
                          ? ColoresApp.acentoVerde
                          : ColoresApp.acentoSecundario,
                      size: 23,
                    ),
                  ),
                ),
                const SizedBox(width: 13),

                // Nombre, contador y progreso visual limpio (sin ClipRRect extra)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        carpeta.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ColoresApp.textoPrincipal,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        resumen,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: carpetaCompleta
                              ? ColoresApp.acentoVerde
                              : ColoresApp.textoSecundario,
                          fontSize: 12,
                          fontWeight: carpetaCompleta
                              ? FontWeight.w500
                              : FontWeight.w400,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (mostrarBarraProgreso) ...[
                        const SizedBox(height: 6),
                        SizedBox(
                          height: 2.5,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: progresoCarpeta,
                                heightFactor: 1.0,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: carpetaCompleta
                                        ? ColoresApp.acentoVerde
                                        : ColoresApp.acentoPrimario,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Badge pastilla para el conteo de videos si hay
                if (carpeta.totalVideosMostrar > 0) ...[
                  const SizedBox(width: 8),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: ColoresApp.fondoTarjetaElevada,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: ColoresApp.bordeSutil,
                        width: 1,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7.5,
                        vertical: 3,
                      ),
                      child: Text(
                        '${carpeta.totalVideosMostrar}',
                        style: const TextStyle(
                          color: ColoresApp.textoSecundario,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                ],

                // Menú contextual refinado (⋮)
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
                  onSelected: (opcion) {
                    if (opcion == 'abrir') {
                      alPresionar();
                    } else if (opcion == 'renombrar') {
                      alRenombrar?.call();
                    } else if (opcion == 'pegar_aqui') {
                      alPegarAqui?.call();
                    } else if (opcion == 'copiar_ruta') {
                      Clipboard.setData(ClipboardData(text: carpeta.ruta));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Ruta copiada al portapapeles'),
                          duration: Duration(seconds: 1),
                        ),
                      );
                    }
                  },
                  itemBuilder: (ctx) {
                    final portapapeles =
                        ServicioGestorArchivos.portapapelesNotifier.value;
                    final puedePegar =
                        alPegarAqui != null &&
                        portapapeles != null &&
                        !portapapeles.estaVacio;
                    return [
                      PopupMenuItem(
                        value: 'abrir',
                        child: Row(
                          children: [
                            Icon(
                              Icons.folder_open_rounded,
                              color: ColoresApp.acentoSecundario,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            const Flexible(
                              child: Text(
                                'Abrir carpeta',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (alRenombrar != null)
                        PopupMenuItem(
                          value: 'renombrar',
                          child: Row(
                            children: [
                              Icon(
                                Icons.drive_file_rename_outline_rounded,
                                color: ColoresApp.acentoPrimario,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              const Flexible(
                                child: Text(
                                  'Renombrar carpeta',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (puedePegar)
                        PopupMenuItem(
                          value: 'pegar_aqui',
                          child: Row(
                            children: [
                              Icon(
                                Icons.content_paste_rounded,
                                color: ColoresApp.acentoVerde,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  'Pegar aquí (${portapapeles.cantidad})',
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
                              child: Text(
                                'Copiar ruta',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ];
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
