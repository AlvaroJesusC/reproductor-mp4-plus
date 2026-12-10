import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constantes/colores_app.dart';
import '../modelos/modelo_carpeta_video.dart';

/// Elemento de lista estilizado para carpetas con estética de colecciones multimedia
/// y barra de progreso discreta cuando la carpeta tiene videos con avance.
class TarjetaCarpeta extends StatelessWidget {
  final ModeloCarpetaVideo carpeta;
  final VoidCallback alPresionar;
  final VoidCallback? alReproducirTodo;

  const TarjetaCarpeta({
    super.key,
    required this.carpeta,
    required this.alPresionar,
    this.alReproducirTodo,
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
      child: Material(
        color: ColoresApp.fondoTarjeta.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(13),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: alPresionar,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: ColoresApp.bordeSutil, width: 0.9),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 4, 9),
              child: Row(
                children: [
                  // Icono de carpeta con gradiente Nocturne Índigo-Cian
                  Container(
                    width: 44,
                    height: 44,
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
                                ColoresApp.acentoPrimario.withValues(
                                  alpha: 0.22,
                                ),
                                ColoresApp.acentoAzul.withValues(alpha: 0.10),
                              ],
                      ),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: carpetaCompleta
                            ? ColoresApp.acentoVerde.withValues(alpha: 0.42)
                            : ColoresApp.acentoSecundario.withValues(
                                alpha: 0.35,
                              ),
                        width: 1,
                      ),
                    ),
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
                  const SizedBox(width: 13),

                  // Nombre, contador y progreso visual limpio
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
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: SizedBox(
                              height: 2.5,
                              child: ColoredBox(
                                color: Colors.white.withValues(alpha: 0.10),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: progresoCarpeta,
                                    heightFactor: 1.0,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: carpetaCompleta
                                            ? ColoresApp.acentoVerde
                                            : null,
                                        gradient: carpetaCompleta
                                            ? null
                                            : const LinearGradient(
                                                colors: [
                                                  ColoresApp.acentoPrimario,
                                                  ColoresApp.acentoAmbar,
                                                ],
                                              ),
                                      ),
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7.5,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: ColoresApp.fondoTarjetaElevada,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: ColoresApp.bordeSutil,
                          width: 1,
                        ),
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
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'abrir',
                        child: Row(
                          children: [
                            Icon(
                              Icons.folder_open_rounded,
                              color: ColoresApp.acentoSecundario,
                              size: 18,
                            ),
                            SizedBox(width: 10),
                            Text('Abrir carpeta'),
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
                            Text('Copiar ruta'),
                          ],
                        ),
                      ),
                    ],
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
