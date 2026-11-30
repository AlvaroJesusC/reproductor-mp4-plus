import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constantes/colores_app.dart';
import 'panel_acoplado_reproductor.dart';

/// Panel adaptativo acoplado para configurar el temporizador de apagado automático.
///
/// - En horizontal: se acopla en el lateral derecho (`256–308 px`).
/// - En vertical: se despliega como hoja compacta inferior.
class ModalTemporizadorApagado extends StatelessWidget {
  static const List<int> _opcionesMinutos = [15, 30, 45, 60, 90, 120];

  final int? segundosRestantes;
  final bool apagarAlTerminarVideo;
  final ValueChanged<int?> alSeleccionarMinutos;
  final ValueChanged<bool> alAlternarFinVideo;

  const ModalTemporizadorApagado({
    super.key,
    required this.segundosRestantes,
    required this.apagarAlTerminarVideo,
    required this.alSeleccionarMinutos,
    required this.alAlternarFinVideo,
  });

  /// Muestra el temporizador acoplado al lateral derecho (horizontal) o abajo (vertical).
  static Future<void> mostrar(
    BuildContext context, {
    required int? segundosRestantes,
    required bool apagarAlTerminarVideo,
    required ValueChanged<int?> alSeleccionarMinutos,
    required ValueChanged<bool> alAlternarFinVideo,
  }) {
    return PanelAcopladoReproductor.mostrar<void>(
      context,
      barrierLabel: 'Cerrar temporizador de apagado',
      barrierColor: Colors.black.withValues(alpha: 0.18),
      builder: (_) => ModalTemporizadorApagado(
        segundosRestantes: segundosRestantes,
        apagarAlTerminarVideo: apagarAlTerminarVideo,
        alSeleccionarMinutos: alSeleccionarMinutos,
        alAlternarFinVideo: alAlternarFinVideo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final esHorizontal = PanelAcopladoReproductor.esHorizontal(context);
    final tieneTemporizadorActivo =
        (segundosRestantes != null && segundosRestantes! > 0) ||
        apagarAlTerminarVideo;

    return PanelAcopladoReproductor(
      factorAnchoHorizontal: 0.36,
      minAnchoHorizontal: 256.0,
      maxAnchoHorizontal: 308.0,
      factorAltoVertical: 0.56,
      minAltoVertical: 260.0,
      maxAltoVertical: 420.0,
      child: Column(
        mainAxisSize: esHorizontal ? MainAxisSize.max : MainAxisSize.min,
        children: [
          const EncabezadoPanelAcoplado(
            icono: Icons.bedtime_rounded,
            titulo: 'Temporizador',
            subtitulo: 'Pausa el video y ahorra batería',
          ),
          Divider(
            height: 1,
            thickness: 0.8,
            color: Colors.white.withValues(alpha: 0.10),
          ),
          if (esHorizontal)
            Expanded(child: _construirContenido(context, tieneTemporizadorActivo))
          else
            Flexible(child: _construirContenido(context, tieneTemporizadorActivo)),
        ],
      ),
    );
  }

  Widget _construirContenido(
    BuildContext context,
    bool tieneTemporizadorActivo,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tieneTemporizadorActivo) ...[
            _BannerTemporizadorActivo(
              apagarAlTerminarVideo: apagarAlTerminarVideo,
              textoRestante: apagarAlTerminarVideo
                  ? 'Al terminar el video actual'
                  : 'Restante: ${_formatearSegundos(segundosRestantes!)}',
              alCancelar: () {
                unawaited(HapticFeedback.lightImpact());
                alSeleccionarMinutos(null);
                alAlternarFinVideo(false);
                Navigator.of(context).pop();
              },
            ),
            const SizedBox(height: 12),
          ],
          const Padding(
            padding: EdgeInsetsDirectional.only(start: 2, bottom: 8),
            child: Text(
              'Detener reproducción en',
              style: TextStyle(
                color: ColoresApp.textoSecundario,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final columnas = constraints.maxWidth >= 290 ? 3 : 2;
              const separacion = 8.0;
              final anchoItem =
                  (constraints.maxWidth - (separacion * (columnas - 1))) /
                  columnas;
              return Wrap(
                spacing: separacion,
                runSpacing: separacion,
                children: _opcionesMinutos.map((minutos) {
                  return SizedBox(
                    width: anchoItem,
                    child: _ChipDuracionTemporizador(
                      minutos: minutos,
                      alPresionar: () {
                        unawaited(HapticFeedback.selectionClick());
                        alSeleccionarMinutos(minutos);
                        alAlternarFinVideo(false);
                        Navigator.of(context).pop();
                      },
                    ),
                  );
                }).toList(growable: false),
              );
            },
          ),
          const SizedBox(height: 12),
          _OpcionFinDeVideo(
            activo: apagarAlTerminarVideo,
            alPresionar: () {
              unawaited(HapticFeedback.selectionClick());
              alAlternarFinVideo(!apagarAlTerminarVideo);
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

  static String _formatearSegundos(int seg) {
    final m = seg ~/ 60;
    final s = seg % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}

class _BannerTemporizadorActivo extends StatelessWidget {
  final bool apagarAlTerminarVideo;
  final String textoRestante;
  final VoidCallback alCancelar;

  const _BannerTemporizadorActivo({
    required this.apagarAlTerminarVideo,
    required this.textoRestante,
    required this.alCancelar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: ColoresApp.acentoAmbar.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: ColoresApp.acentoAmbar.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.timer_outlined,
            color: ColoresApp.acentoAmbar,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              textoRestante,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: ColoresApp.acentoAmbar,
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              minimumSize: const Size(44, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: alCancelar,
            child: const Text(
              'Cancelar',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChipDuracionTemporizador extends StatelessWidget {
  final int minutos;
  final VoidCallback alPresionar;

  const _ChipDuracionTemporizador({
    required this.minutos,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$minutos minutos',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: alPresionar,
          child: Ink(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 0.9,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  child: Text(
                    '$minutos min',
                    style: const TextStyle(
                      color: ColoresApp.textoPrincipal,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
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

class _OpcionFinDeVideo extends StatelessWidget {
  final bool activo;
  final VoidCallback alPresionar;

  const _OpcionFinDeVideo({required this.activo, required this.alPresionar});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: activo,
      label: 'Al terminar el video actual',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: alPresionar,
          child: Ink(
            decoration: BoxDecoration(
              color: activo
                  ? ColoresApp.acentoPrimario.withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: activo
                    ? ColoresApp.acentoPrimario.withValues(alpha: 0.65)
                    : Colors.white.withValues(alpha: 0.09),
                width: activo ? 1.1 : 0.8,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      activo
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_off_rounded,
                      color: activo
                          ? ColoresApp.acentoPrimario
                          : ColoresApp.textoSecundario,
                      size: 19,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Al terminar el video actual',
                        style: TextStyle(
                          color: activo
                              ? Colors.white
                              : ColoresApp.textoPrincipal,
                          fontSize: 13,
                          fontWeight: activo
                              ? FontWeight.w700
                              : FontWeight.w500,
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
