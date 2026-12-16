import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constantes/colores_app.dart';
import '../modelos/modelo_paleta_acento.dart';
import '../servicios/servicio_preferencias.dart';

/// Ventana emergente para elegir el color de acento principal de la aplicación.
///
/// Aplica el cambio en vivo sobre toda la interfaz en cuanto el usuario toca
/// una paleta, permitiéndole previsualizar y comparar antes de cerrar.
final class DialogoColorAcento extends StatelessWidget {
  const DialogoColorAcento({super.key});

  /// Abre la ventana emergente de selección de color de acento.
  static Future<PaletaAcentoApp?> mostrar(BuildContext context) {
    return showDialog<PaletaAcentoApp>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.68),
      builder: (ctx) => const DialogoColorAcento(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PaletaAcentoApp>(
      valueListenable: ServicioPreferencias.paletaAcentoNotifier,
      builder: (context, paletaActiva, _) {
        return Dialog(
          backgroundColor: ColoresApp.fondoSecundario,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: paletaActiva.acentoPrimario.withValues(alpha: 0.35),
              width: 1.1,
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400, maxHeight: 580),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 18, 12, 14),
                  child: Row(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              paletaActiva.acentoPrimario,
                              paletaActiva.acentoPrimarioOscuro,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: SizedBox(
                          width: 38,
                          height: 38,
                          child: Icon(
                            Icons.palette_rounded,
                            color: paletaActiva.textoSobreAcento,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Color de acento',
                              style: TextStyle(
                                color: ColoresApp.textoPrincipal,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Toca un color para aplicarlo al instante',
                              style: TextStyle(
                                color: ColoresApp.textoSecundario,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cerrar',
                        onPressed: () => Navigator.of(context).pop(paletaActiva),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: ColoresApp.textoSecundario,
                          size: 21,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 0.8,
                  color: ColoresApp.bordeSutil,
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final paleta in PaletaAcentoApp.values)
                          _FilaOpcionPaleta(
                            paleta: paleta,
                            seleccionada: paleta == paletaActiva,
                            alSeleccionar: () {
                              unawaited(HapticFeedback.selectionClick());
                              unawaited(
                                ServicioPreferencias.guardarPaletaAcento(paleta),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 0.8,
                  color: ColoresApp.bordeSutil,
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: paletaActiva.acentoPrimario,
                          foregroundColor: paletaActiva.textoSobreAcento,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          unawaited(HapticFeedback.selectionClick());
                          Navigator.of(context).pop(paletaActiva);
                        },
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text(
                          'Listo',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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
}

final class _FilaOpcionPaleta extends StatelessWidget {
  final PaletaAcentoApp paleta;
  final bool seleccionada;
  final VoidCallback alSeleccionar;

  const _FilaOpcionPaleta({
    required this.paleta,
    required this.seleccionada,
    required this.alSeleccionar,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Semantics(
        button: true,
        selected: seleccionada,
        label: '${paleta.nombre}: ${paleta.descripcion}',
        child: Material(
          color: seleccionada
              ? paleta.acentoPrimario.withValues(alpha: 0.14)
              : ColoresApp.fondoTarjeta,
          borderRadius: BorderRadius.circular(13),
          child: InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: alSeleccionar,
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: seleccionada
                      ? paleta.acentoPrimario.withValues(alpha: 0.65)
                      : ColoresApp.bordeSutil,
                  width: seleccionada ? 1.4 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          paleta.acentoSecundario,
                          paleta.acentoPrimario,
                          paleta.acentoPrimarioOscuro,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.28),
                        width: 1.2,
                      ),
                      boxShadow: seleccionada
                          ? [
                              BoxShadow(
                                color: paleta.acentoPrimario.withValues(
                                  alpha: 0.42,
                                ),
                                blurRadius: 10,
                                spreadRadius: 0.5,
                              ),
                            ]
                          : null,
                    ),
                    child: seleccionada
                        ? Icon(
                            Icons.check_rounded,
                            color: paleta.textoSobreAcento,
                            size: 18,
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          paleta.nombre,
                          style: TextStyle(
                            color: seleccionada
                                ? paleta.acentoSecundario
                                : ColoresApp.textoPrincipal,
                            fontSize: 14,
                            fontWeight: seleccionada
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          paleta.descripcion,
                          style: const TextStyle(
                            color: ColoresApp.textoSecundario,
                            fontSize: 11.5,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (seleccionada) ...[
                    const SizedBox(width: 8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: paleta.acentoPrimario.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: paleta.acentoPrimario.withValues(alpha: 0.45),
                          width: 0.9,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Text(
                          'Activo',
                          style: TextStyle(
                            color: paleta.acentoSecundario,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
