import 'package:flutter/material.dart';

import '../../constantes/colores_app.dart';
import '../../servicios/servicio_preferencias.dart';

/// Borde al que se ancla un panel acoplado en orientación horizontal.
enum LadoAnclajeHorizontal { derecho, izquierdo }

/// Contenedor y lanzador adaptativo reutilizable para paneles del reproductor.
///
/// Evita diálogos centrados que bloqueen el centro del video:
/// - En orientación horizontal (`width > height`): se acopla como panel lateral
///   estrecho en el borde derecho (o izquierdo si se solicita), deslizando desde
///   ese borde con gesto de arrastre para cerrar.
/// - En orientación vertical (`height >= width`): se acopla como hoja compacta
///   inferior con tirador superior y gesto de deslizar hacia abajo para cerrar,
///   dejando libre el video en la mitad superior.
class PanelAcopladoReproductor extends StatelessWidget {
  /// Superficie Obsidian cinemática de alta legibilidad sin coste de `BackdropFilter`.
  static const Color fondoObsidian = Color(0xE00A0E17);

  /// Superficie Obsidian más translúcida para paneles de ajuste en vivo sobre video.
  static const Color fondoObsidianTranslucido = Color(0xCC0A0E17);

  final Widget child;
  final LadoAnclajeHorizontal ladoHorizontal;
  final double factorAnchoHorizontal;
  final double minAnchoHorizontal;
  final double maxAnchoHorizontal;
  final double factorAltoVertical;
  final double minAltoVertical;
  final double maxAltoVertical;
  /// Si se omite (`null`), utiliza automáticamente la opacidad calibrada por el usuario
  /// desde [ServicioPreferencias.opacidadPanelesNotifier].
  final Color? colorFondo;
  final bool mostrarTiradorEnVertical;
  final bool expandirAltoEnHorizontal;

  const PanelAcopladoReproductor({
    super.key,
    required this.child,
    this.ladoHorizontal = LadoAnclajeHorizontal.derecho,
    this.factorAnchoHorizontal = 0.36,
    this.minAnchoHorizontal = 256.0,
    this.maxAnchoHorizontal = 320.0,
    this.factorAltoVertical = 0.58,
    this.minAltoVertical = 240.0,
    this.maxAltoVertical = 460.0,
    this.colorFondo,
    this.mostrarTiradorEnVertical = true,
    this.expandirAltoEnHorizontal = true,
  });

  /// Abre una ruta transparente con [child] acoplado a un lateral (horizontal)
  /// o al borde inferior (vertical), respetando `disableAnimations`.
  static Future<T?> mostrar<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    required String barrierLabel,
    LadoAnclajeHorizontal ladoHorizontal = LadoAnclajeHorizontal.derecho,
    Color barrierColor = const Color(0x26000000),
    bool usarNavegadorRaiz = true,
  }) {
    final reducirMovimiento = MediaQuery.disableAnimationsOf(context);
    final tamanoInicial = MediaQuery.sizeOf(context);
    final esHorizontalInicial = tamanoInicial.width > tamanoInicial.height;

    return Navigator.of(context, rootNavigator: usarNavegadorRaiz).push<T>(
      PageRouteBuilder<T>(
        opaque: false,
        barrierDismissible: true,
        barrierLabel: barrierLabel,
        barrierColor: barrierColor,
        transitionDuration: reducirMovimiento
            ? Duration.zero
            : const Duration(milliseconds: 220),
        reverseTransitionDuration: reducirMovimiento
            ? Duration.zero
            : const Duration(milliseconds: 240),
        pageBuilder: (ctx, anim, secondaryAnim) {
          final size = MediaQuery.sizeOf(ctx);
          final esHorizontal = size.width > size.height;
          final AlignmentGeometry alineacion = esHorizontal
              ? (ladoHorizontal == LadoAnclajeHorizontal.derecho
                    ? AlignmentDirectional.centerEnd
                    : AlignmentDirectional.centerStart)
              : Alignment.bottomCenter;

          return Align(
            alignment: alineacion,
            child: RepaintBoundary(child: builder(ctx)),
          );
        },
        transitionsBuilder: (ctx, anim, secondaryAnim, child) {
          if (reducirMovimiento) return child;
          final curva = CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInOutCubic,
          );
          final Offset origen;
          if (esHorizontalInicial) {
            origen = ladoHorizontal == LadoAnclajeHorizontal.derecho
                ? const Offset(1.0, 0.0)
                : const Offset(-1.0, 0.0);
          } else {
            origen = const Offset(0.0, 1.0);
          }

          return FadeTransition(
            opacity: CurvedAnimation(
              parent: anim,
              curve: Curves.easeOut,
              reverseCurve: Curves.easeIn,
            ),
            child: SlideTransition(
              position: Tween<Offset>(
                begin: origen,
                end: Offset.zero,
              ).animate(curva),
              child: child,
            ),
          );
        },
      ),
    );
  }

  /// Indica si el tamaño actual de ventana corresponde a orientación horizontal.
  static bool esHorizontal(BuildContext context) {
    final tamano = MediaQuery.sizeOf(context);
    return tamano.width > tamano.height;
  }

  @override
  Widget build(BuildContext context) {
    final tamano = MediaQuery.sizeOf(context);
    final esHorizontal = tamano.width > tamano.height;
    final esDerecho = ladoHorizontal == LadoAnclajeHorizontal.derecho;

    final double anchoPanel = esHorizontal
        ? (tamano.width * factorAnchoHorizontal).clamp(
            minAnchoHorizontal,
            maxAnchoHorizontal,
          )
        : tamano.width.clamp(280.0, 460.0);

    final double altoMaximoVertical = (tamano.height * factorAltoVertical)
        .clamp(minAltoVertical, maxAltoVertical);

    final BorderRadiusGeometry radioBorde = esHorizontal
        ? (esDerecho
              ? const BorderRadiusDirectional.horizontal(
                  start: Radius.circular(18),
                )
              : const BorderRadiusDirectional.horizontal(
                  end: Radius.circular(18),
                ))
        : const BorderRadius.vertical(top: Radius.circular(20));

    final Offset offsetSombra = esHorizontal
        ? (esDerecho ? const Offset(-6, 0) : const Offset(6, 0))
        : const Offset(0, -6);

    final contenidoPanel = SafeArea(
      left: !esHorizontal || !esDerecho,
      top: esHorizontal,
      right: !esHorizontal || esDerecho,
      bottom: true,
      child: Column(
        mainAxisSize: (esHorizontal && expandirAltoEnHorizontal)
            ? MainAxisSize.max
            : MainAxisSize.min,
        children: [
          if (!esHorizontal && mostrarTiradorEnVertical)
            const _TiradorPanelInferior(),
          if (esHorizontal && expandirAltoEnHorizontal)
            Expanded(child: child)
          else
            Flexible(child: child),
        ],
      ),
    );

    Widget construirContenedor(Color colorSuperficie) {
      return Container(
        width: anchoPanel,
        height: (esHorizontal && expandirAltoEnHorizontal)
            ? double.infinity
            : null,
        constraints: esHorizontal
            ? BoxConstraints(maxHeight: tamano.height)
            : BoxConstraints(maxHeight: altoMaximoVertical),
        decoration: BoxDecoration(
          color: colorSuperficie,
          borderRadius: radioBorde,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.14),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.42),
              blurRadius: 20,
              offset: offsetSombra,
            ),
          ],
        ),
        child: contenidoPanel,
      );
    }

    return Material(
      color: Colors.transparent,
      child: GestureDetector(
        onHorizontalDragEnd: esHorizontal
            ? (details) {
                final velocidad = details.primaryVelocity ?? 0.0;
                final debeCerrar = esDerecho
                    ? velocidad > 420.0
                    : velocidad < -420.0;
                if (debeCerrar) {
                  Navigator.of(context).pop();
                }
              }
            : null,
        onVerticalDragEnd: !esHorizontal
            ? (details) {
                if ((details.primaryVelocity ?? 0.0) > 420.0) {
                  Navigator.of(context).pop();
                }
              }
            : null,
        child: colorFondo != null
            ? construirContenedor(colorFondo!)
            : ValueListenableBuilder<double>(
                valueListenable: ServicioPreferencias.opacidadPanelesNotifier,
                builder: (context, opacidad, _) {
                  return construirContenedor(
                    ServicioPreferencias.colorFondoPanelReproductor(opacidad),
                  );
                },
              ),
      ),
    );
  }
}

/// Encabezado compacto y coherente para paneles acoplados del reproductor.
class EncabezadoPanelAcoplado extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String? subtitulo;
  final Widget? accionExtra;
  final VoidCallback? alCerrar;

  const EncabezadoPanelAcoplado({
    super.key,
    required this.icono,
    required this.titulo,
    this.subtitulo,
    this.accionExtra,
    this.alCerrar,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: ColoresApp.acentoPrimario.withValues(alpha: 0.20),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icono, color: ColoresApp.acentoPrimario, size: 16),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ColoresApp.textoPrincipal,
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.15,
                  ),
                ),
                if (subtitulo != null && subtitulo!.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    subtitulo!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ColoresApp.textoSecundario,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (accionExtra != null) ...[
            const SizedBox(width: 4),
            accionExtra!,
          ],
          IconButton(
            icon: const Icon(
              Icons.close_rounded,
              color: Colors.white70,
              size: 19,
            ),
            visualDensity: VisualDensity.compact,
            tooltip: 'Cerrar',
            onPressed: alCerrar ?? () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _TiradorPanelInferior extends StatelessWidget {
  const _TiradorPanelInferior();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: Center(
        child: Container(
          width: 34,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.24),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}
