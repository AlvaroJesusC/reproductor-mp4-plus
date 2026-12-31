import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constantes/colores_app.dart';
import '../../widgets/micro_interacciones.dart';
import 'modelo_video_compartido.dart';
import 'servicio_bandeja_telegram.dart';

/// Botón minimalista para la barra superior (`AppBar`) que abre la Bandeja de Telegram.
///
/// - **Sin videos:** ícono discreto acorde a la barra superior.
/// - **Con pendientes ya vistos:** indicador numérico sutil sin distracción.
/// - **Con videos nuevos sin ver:** se ilumina con un halo cian/Telegram suave y
///   respiración continua (desactivada automáticamente con movimiento reducido).
class BotonBandejaTelegram extends StatefulWidget {
  final VoidCallback alPresionar;

  const BotonBandejaTelegram({super.key, required this.alPresionar});

  @override
  State<BotonBandejaTelegram> createState() => _BotonBandejaTelegramState();
}

class _BotonBandejaTelegramState extends State<BotonBandejaTelegram>
    with SingleTickerProviderStateMixin {
  static const Color _cianTelegram = Color(0xFF38BDF8);
  static const Color _cianTelegramBrillante = Color(0xFF7DD3FC);

  late final AnimationController _controladorBrillo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1650),
  );
  late final Animation<double> _curvaBrillo = CurvedAnimation(
    parent: _controladorBrillo,
    curve: Curves.easeInOut,
  );

  @override
  void initState() {
    super.initState();
    ServicioBandejaTelegram.estadoNotifier.addListener(_sincronizarAnimacion);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sincronizarAnimacion();
  }

  @override
  void dispose() {
    ServicioBandejaTelegram.estadoNotifier.removeListener(
      _sincronizarAnimacion,
    );
    _controladorBrillo.dispose();
    super.dispose();
  }

  void _sincronizarAnimacion() {
    if (!mounted) return;
    final tieneNuevos = ServicioBandejaTelegram.estadoNotifier.value.tieneNuevos;
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);

    if (tieneNuevos && !sinAnimacion) {
      if (!_controladorBrillo.isAnimating) {
        _controladorBrillo.repeat(reverse: true);
      }
    } else {
      if (_controladorBrillo.isAnimating) {
        _controladorBrillo.stop();
      }
      _controladorBrillo.value = tieneNuevos ? 0.85 : 0.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ValueListenableBuilder<EstadoBandejaTelegram>(
        valueListenable: ServicioBandejaTelegram.estadoNotifier,
        builder: (context, estado, _) {
          final tieneNuevos = estado.tieneNuevos;
          final tienePendientes = estado.tienePendientes;
          final contador = tieneNuevos
              ? estado.cantidadNuevos
              : estado.cantidadTotal;
          final textoBadge = contador > 99 ? '99+' : '$contador';
          final tooltip = tieneNuevos
              ? 'Bandeja de Telegram · ${estado.cantidadNuevos} ${estado.cantidadNuevos == 1 ? 'nuevo' : 'nuevos'}'
              : tienePendientes
              ? 'Bandeja de Telegram · ${estado.cantidadTotal} por organizar'
              : 'Bandeja de Telegram';

          return Tooltip(
            message: tooltip,
            child: EfectoPresionSuave(
              escalaPresionado: 0.90,
              child: Semantics(
                button: true,
                label: tooltip,
                child: InkWell(
                  onTap: () {
                    unawaited(HapticFeedback.selectionClick());
                    widget.alPresionar();
                  },
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: AnimatedBuilder(
                        animation: _curvaBrillo,
                        builder: (context, child) {
                          final pulso = tieneNuevos ? _curvaBrillo.value : 0.0;
                          final alfaFondo = tieneNuevos
                              ? 0.14 + (pulso * 0.14)
                              : tienePendientes
                              ? 0.10
                              : 0.0;
                          final alfaBorde = tieneNuevos
                              ? 0.45 + (pulso * 0.40)
                              : tienePendientes
                              ? 0.24
                              : 0.0;

                          return Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: tieneNuevos || tienePendientes
                                      ? _cianTelegram.withValues(
                                          alpha: alfaFondo,
                                        )
                                      : Colors.transparent,
                                  border: tieneNuevos || tienePendientes
                                      ? Border.all(
                                          color: _cianTelegram.withValues(
                                            alpha: alfaBorde,
                                          ),
                                          width: tieneNuevos ? 1.25 : 1.0,
                                        )
                                      : null,
                                  boxShadow: tieneNuevos
                                      ? [
                                          BoxShadow(
                                            color: _cianTelegram.withValues(
                                              alpha: 0.26 + (pulso * 0.28),
                                            ),
                                            blurRadius: 10 + (pulso * 6),
                                            spreadRadius: 0.5 + (pulso * 1.2),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Center(
                                  child: Transform.translate(
                                    offset: const Offset(0.5, -0.5),
                                    child: Transform.rotate(
                                      angle: -0.45,
                                      child: Icon(
                                        Icons.send_rounded,
                                        size: 18,
                                        color: tieneNuevos
                                            ? _cianTelegramBrillante
                                            : tienePendientes
                                            ? _cianTelegram.withValues(
                                                alpha: 0.88,
                                              )
                                            : ColoresApp.textoSecundario,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (tienePendientes)
                                Positioned(
                                  top: -2,
                                  right: -3,
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minWidth: 16,
                                      minHeight: 16,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: tieneNuevos
                                          ? _cianTelegram
                                          : ColoresApp.fondoTarjetaElevada,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: ColoresApp.fondoPrincipal,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Text(
                                      textoBadge,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: tieneNuevos
                                            ? const Color(0xFF04131C)
                                            : ColoresApp.textoPrincipal,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        height: 1.15,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
