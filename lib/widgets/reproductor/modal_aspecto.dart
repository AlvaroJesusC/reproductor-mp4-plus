import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constantes/colores_app.dart';
import '../../modelos/modelo_opciones_reproduccion.dart';
import 'panel_acoplado_reproductor.dart';

/// Panel adaptativo acoplado para elegir la relación de aspecto del video en vivo.
///
/// - En horizontal: se acopla en el lateral derecho (`244–292 px`) con barrera
///   transparente para comprobar el encuadre del video en tiempo real sin tapar el centro.
/// - En vertical: se despliega como hoja compacta inferior para mantener despejado el video.
class ModalAspecto extends StatefulWidget {
  final ModoRelacionAspecto aspectoActual;
  final ValueChanged<ModoRelacionAspecto> alSeleccionarAspecto;

  const ModalAspecto({
    super.key,
    required this.aspectoActual,
    required this.alSeleccionarAspecto,
  });

  /// Muestra el panel de ajuste de pantalla acoplado al lateral derecho o abajo.
  static Future<void> mostrar(
    BuildContext context, {
    required ModoRelacionAspecto aspectoActual,
    required ValueChanged<ModoRelacionAspecto> alSeleccionarAspecto,
  }) {
    return PanelAcopladoReproductor.mostrar<void>(
      context,
      barrierLabel: 'Cerrar ajuste de pantalla',
      // Barrera transparente para evaluar el recorte/encuadre del video en vivo
      barrierColor: Colors.transparent,
      builder: (_) => ModalAspecto(
        aspectoActual: aspectoActual,
        alSeleccionarAspecto: alSeleccionarAspecto,
      ),
    );
  }

  @override
  State<ModalAspecto> createState() => _ModalAspectoState();
}

class _ModalAspectoState extends State<ModalAspecto> {
  late ModoRelacionAspecto _aspectoSeleccionado;

  @override
  void initState() {
    super.initState();
    _aspectoSeleccionado = widget.aspectoActual;
  }

  void _seleccionarModo(ModoRelacionAspecto modo) {
    if (_aspectoSeleccionado == modo) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() => _aspectoSeleccionado = modo);
    widget.alSeleccionarAspecto(modo);
  }

  @override
  Widget build(BuildContext context) {
    final esHorizontal = PanelAcopladoReproductor.esHorizontal(context);

    return PanelAcopladoReproductor(
      factorAnchoHorizontal: 0.34,
      minAnchoHorizontal: 244.0,
      maxAnchoHorizontal: 292.0,
      factorAltoVertical: 0.56,
      minAltoVertical: 260.0,
      maxAltoVertical: 420.0,
      child: Column(
        mainAxisSize: esHorizontal ? MainAxisSize.max : MainAxisSize.min,
        children: [
          const EncabezadoPanelAcoplado(
            icono: Icons.aspect_ratio_rounded,
            titulo: 'Ajuste de pantalla',
            subtitulo: 'Vista previa en tiempo real',
          ),
          Divider(
            height: 1,
            thickness: 0.8,
            color: Colors.white.withValues(alpha: 0.10),
          ),
          if (esHorizontal)
            Expanded(child: _construirListaOpciones(shrinkWrap: false))
          else
            Flexible(child: _construirListaOpciones(shrinkWrap: true)),
        ],
      ),
    );
  }

  Widget _construirListaOpciones({required bool shrinkWrap}) {
    return ListView.builder(
      shrinkWrap: shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      itemCount: ModoRelacionAspecto.values.length,
      itemBuilder: (context, index) {
        final modo = ModoRelacionAspecto.values[index];
        return _OpcionModoAspecto(
          modo: modo,
          seleccionado: modo == _aspectoSeleccionado,
          alPresionar: () => _seleccionarModo(modo),
        );
      },
    );
  }
}

class _OpcionModoAspecto extends StatelessWidget {
  final ModoRelacionAspecto modo;
  final bool seleccionado;
  final VoidCallback alPresionar;

  const _OpcionModoAspecto({
    required this.modo,
    required this.seleccionado,
    required this.alPresionar,
  });

  static IconData _iconoPara(ModoRelacionAspecto modo) => switch (modo) {
    ModoRelacionAspecto.ajustar => Icons.fit_screen_rounded,
    ModoRelacionAspecto.rellenar => Icons.crop_free_rounded,
    ModoRelacionAspecto.dieciseisNueve => Icons.crop_16_9_rounded,
    ModoRelacionAspecto.cuatroTres => Icons.crop_landscape_rounded,
    ModoRelacionAspecto.original => Icons.photo_size_select_actual_outlined,
  };

  static String _descripcionPara(ModoRelacionAspecto modo) => switch (modo) {
    ModoRelacionAspecto.ajustar => 'Mantiene la proporción completa',
    ModoRelacionAspecto.rellenar => 'Llena la pantalla sin bordes negros',
    ModoRelacionAspecto.dieciseisNueve => 'Panorámico estándar 16:9',
    ModoRelacionAspecto.cuatroTres => 'Relación clásica 4:3',
    ModoRelacionAspecto.original => 'Escala nativa del archivo',
  };

  @override
  Widget build(BuildContext context) {
    final descripcion = _descripcionPara(modo);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Semantics(
        button: true,
        selected: seleccionado,
        label: '${modo.etiqueta}, $descripcion',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(11),
            onTap: alPresionar,
            child: Ink(
              decoration: BoxDecoration(
                color: seleccionado
                    ? ColoresApp.acentoPrimario.withValues(alpha: 0.18)
                    : Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: seleccionado
                      ? ColoresApp.acentoPrimario.withValues(alpha: 0.65)
                      : Colors.white.withValues(alpha: 0.08),
                  width: seleccionado ? 1.1 : 0.8,
                ),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 46),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _iconoPara(modo),
                        size: 19,
                        color: seleccionado
                            ? ColoresApp.acentoPrimario
                            : ColoresApp.textoSecundario,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              modo.etiqueta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: seleccionado
                                    ? Colors.white
                                    : ColoresApp.textoPrincipal,
                                fontSize: 13,
                                fontWeight: seleccionado
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 1.5),
                            Text(
                              descripcion,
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
                      const SizedBox(width: 6),
                      Icon(
                        seleccionado
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_off_rounded,
                        size: 18,
                        color: seleccionado
                            ? ColoresApp.acentoPrimario
                            : Colors.white30,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
