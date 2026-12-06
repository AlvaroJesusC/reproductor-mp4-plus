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

  /// Duración de entrada ultrarrápida optimizada para pantallas 60/120/144Hz.
  static const Duration duracionEntrada = Duration(milliseconds: 150);

  /// Duración de salida ágil sin arrastre visual.
  static const Duration duracionSalida = Duration(milliseconds: 125);

  /// Curva expo-out que alcanza el 80% del recorrido en los primeros ~55ms.
  static const Curve curvaEntrada = Cubic(0.16, 1.0, 0.3, 1.0);

  /// Curva de cierre nítida.
  static const Curve curvaSalida = Curves.easeInCubic;

  static final Tween<Offset> tweenDerecha = Tween<Offset>(
    begin: const Offset(1.0, 0.0),
    end: Offset.zero,
  );
  static final Tween<Offset> tweenIzquierda = Tween<Offset>(
    begin: const Offset(-1.0, 0.0),
    end: Offset.zero,
  );
  static final Tween<Offset> tweenInferior = Tween<Offset>(
    begin: const Offset(0.0, 1.0),
    end: Offset.zero,
  );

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

    return Navigator.of(context, rootNavigator: usarNavegadorRaiz).push<T>(
      PageRouteBuilder<T>(
        opaque: false,
        barrierDismissible: true,
        barrierLabel: barrierLabel,
        barrierColor: barrierColor,
        transitionDuration: reducirMovimiento ? Duration.zero : duracionEntrada,
        reverseTransitionDuration: reducirMovimiento
            ? Duration.zero
            : duracionSalida,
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
          // Calcula el borde activo dinámicamente para que, si se rota la pantalla
          // con el panel abierto, cierre siempre hacia el borde al que está acoplado.
          final size = MediaQuery.sizeOf(ctx);
          final esHorizontal = size.width > size.height;
          final Tween<Offset> tween;
          if (esHorizontal) {
            tween = ladoHorizontal == LadoAnclajeHorizontal.derecho
                ? tweenDerecha
                : tweenIzquierda;
          } else {
            tween = tweenInferior;
          }

          return TransicionDeslizamientoPanel(
            animation: anim,
            tween: tween,
            child: child,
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
        ? (esDerecho ? const Offset(-2, 0) : const Offset(2, 0))
        : const Offset(0, -2);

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

    Widget construirContenedor(Color colorSuperficie, Widget? contenido) {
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
            color: Colors.white.withValues(alpha: 0.15),
            width: 1.0,
          ),
          // Sombra ligera de bajo coste GPU para evitar blur Gaussian pesado sobre el Surface de video
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.30),
              blurRadius: 6,
              offset: offsetSombra,
            ),
          ],
        ),
        child: contenido,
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
            ? construirContenedor(colorFondo!, contenidoPanel)
            : ValueListenableBuilder<double>(
                valueListenable: ServicioPreferencias.opacidadPanelesNotifier,
                child: contenidoPanel,
                builder: (context, opacidad, contenido) {
                  return construirContenedor(
                    ServicioPreferencias.colorFondoPanelReproductor(opacidad),
                    contenido,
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

/// Transición de deslizamiento pura en GPU (`SlideTransition` sin `saveLayer`)
/// que gestiona y libera correctamente el ciclo de vida de su [CurvedAnimation]
/// para evitar fugas de `statusListener` y alocaciones por fotograma.
class TransicionDeslizamientoPanel extends StatefulWidget {
  final Animation<double> animation;
  final Tween<Offset> tween;
  final Widget child;

  const TransicionDeslizamientoPanel({
    super.key,
    required this.animation,
    required this.tween,
    required this.child,
  });

  @override
  State<TransicionDeslizamientoPanel> createState() =>
      _TransicionDeslizamientoPanelState();
}

class _TransicionDeslizamientoPanelState
    extends State<TransicionDeslizamientoPanel> {
  late CurvedAnimation _curva;
  late Animation<Offset> _posicion;

  @override
  void initState() {
    super.initState();
    _curva = CurvedAnimation(
      parent: widget.animation,
      curve: PanelAcopladoReproductor.curvaEntrada,
      reverseCurve: PanelAcopladoReproductor.curvaSalida,
    );
    _posicion = widget.tween.animate(_curva);
  }

  @override
  void didUpdateWidget(covariant TransicionDeslizamientoPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _curva.dispose();
      _curva = CurvedAnimation(
        parent: widget.animation,
        curve: PanelAcopladoReproductor.curvaEntrada,
        reverseCurve: PanelAcopladoReproductor.curvaSalida,
      );
      _posicion = widget.tween.animate(_curva);
    } else if (oldWidget.tween != widget.tween) {
      _posicion = widget.tween.animate(_curva);
    }
  }

  @override
  void dispose() {
    _curva.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(position: _posicion, child: widget.child);
  }
}
