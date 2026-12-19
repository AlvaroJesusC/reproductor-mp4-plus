import 'dart:ui';

import 'package:flutter/material.dart';

import '../modelos/modelo_config_glassmorphism.dart';
import '../servicios/servicio_preferencias.dart';

/// Superficie reutilizable de **Glassmorphism** (vidrio esmerilado) optimizada
/// para pantallas de 60/120/144 Hz sin artefactos ni lag sobre video.
///
/// Estrategia híbrida de cero lag:
/// - **Desactivado:** omite por completo `BackdropFilter` y `Clip*`, pintando
///   un `DecoratedBox` ligero de respaldo.
/// - **Botones y OSD del reproductor (`esBotonReproductor: true`):** usa
///   **cristal óptico sin `BackdropFilter`** (gradiente especular translúcido +
///   borde luminoso). Esto elimina dos problemas reales en Android/Flutter:
///   1. El parpadeo/salto visual que produce `BackdropFilter` dentro de
///      `AnimatedOpacity` / `FadeTransition` al aparecer los controles.
///   2. El cuello de botella GPU de ejecutar múltiples blurs en tiempo real
///      sobre una textura de video en movimiento a 60/120/144 FPS.
/// - **Barra inferior y mini-reproductor (`esBotonReproductor: false`):** usa
///   `BackdropFilter` real ligero (`sigma` acotado a `3.7–10.5`,
///   `TileMode.clamp` para evitar halos en los bordes) aislado en
///   `RepaintBoundary`.
class SuperficieGlass extends StatelessWidget {
  final Widget child;
  final BorderRadiusGeometry? borderRadius;
  final bool esCircular;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;

  /// Si es `true`, obedece también [ConfigGlassmorphism.aplicarEnBotonesReproductor]
  /// y renderiza cristal óptico 144Hz (sin `BackdropFilter`) para evitar lag y
  /// artefactos al desvanecer controles sobre la textura de video.
  final bool esBotonReproductor;

  /// Permite forzar o desactivar el `BackdropFilter` real. Por defecto se usa
  /// únicamente fuera de botones del reproductor (`!esBotonReproductor`).
  final bool? usarBlurReal;

  /// Color base del tinte del vidrio (sin alfa). Se combina con la intensidad.
  final Color colorTinte;

  /// Multiplicador opcional sobre el alfa del tinte (`1.0` por defecto).
  final double multiplicadorTinte;

  /// Color explícito para el micro-borde luminoso (ej. acento o ámbar).
  /// Si es `null`, usa blanco translúcido calibrado por la intensidad.
  final Color? colorBorde;

  /// Grosor del borde cuando el efecto está activo.
  final double grosorBorde;

  /// Si se indica, reemplaza el borde perimetral por uno personalizado
  /// (por ejemplo, solo el borde superior para la barra de navegación inferior).
  final BoxBorder? bordeActivo;

  /// Sombras opcionales aplicadas fuera del recorte.
  final List<BoxShadow>? sombras;

  /// Decoración ligera de respaldo cuando el Glassmorphism está desactivado.
  final Color colorRespaldo;
  final BoxBorder? bordeRespaldo;

  /// Permite inyectar una configuración explícita (vista previa en Ajustes o pruebas).
  final ConfigGlassmorphism? configOverride;

  /// Desactiva el `RepaintBoundary` interno si el padre ya proporciona uno.
  final bool aislarRepintado;

  /// Si es `true`, aplica el mismo `borderRadius` al recorte interno del contenido.
  final bool recortarContenido;

  const SuperficieGlass({
    super.key,
    required this.child,
    this.borderRadius,
    this.esCircular = false,
    this.padding,
    this.width,
    this.height,
    this.esBotonReproductor = false,
    this.usarBlurReal,
    this.colorTinte = const Color(0xFF0A0D14),
    this.multiplicadorTinte = 1.0,
    this.colorBorde,
    this.grosorBorde = 1.0,
    this.bordeActivo,
    this.sombras,
    this.colorRespaldo = const Color(0x80000000),
    this.bordeRespaldo,
    this.configOverride,
    this.aislarRepintado = true,
    this.recortarContenido = true,
  });

  Widget _envolverRecorte(
    Widget contenido,
    BorderRadiusGeometry radioEfectivo,
  ) {
    if (!recortarContenido) return contenido;
    if (esCircular) return ClipOval(child: contenido);
    if (radioEfectivo == BorderRadius.zero) return contenido;
    return ClipRRect(borderRadius: radioEfectivo, child: contenido);
  }

  Widget _construirContenido(ConfigGlassmorphism config, Widget contenido) {
    final activo = config.activoPara(esBotonReproductor: esBotonReproductor);
    final contenidoConPadding = padding != null
        ? Padding(padding: padding!, child: contenido)
        : contenido;

    final Widget cajaContenido = (width != null || height != null)
        ? SizedBox(width: width, height: height, child: contenidoConPadding)
        : contenidoConPadding;

    final BorderRadiusGeometry radioEfectivo =
        borderRadius ?? BorderRadius.circular(14);

    if (!activo) {
      final decoracionRespaldo = BoxDecoration(
        color: colorRespaldo,
        shape: esCircular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: esCircular ? null : radioEfectivo,
        border: bordeRespaldo,
        boxShadow: sombras,
      );
      return DecoratedBox(
        decoration: decoracionRespaldo,
        child: _envolverRecorte(cajaContenido, radioEfectivo),
      );
    }

    final bordeEfectivo =
        bordeActivo ??
        Border.all(
          color:
              colorBorde ?? Colors.white.withValues(alpha: config.opacidadBorde),
          width: grosorBorde,
        );
    final alfaTinte = (config.factorTinteFondo * multiplicadorTinte).clamp(
      0.18,
      0.78,
    );
    final reflejoAlfa = config.opacidadReflejo;
    final aplicarBlurReal = usarBlurReal ?? !esBotonReproductor;

    // 1. MODO CRISTAL ÓPTICO 144Hz (Botones y OSD sobre video: 0 BackdropFilter, 0 lag, 0 parpadeo)
    if (!aplicarBlurReal) {
      final tinteBase = colorTinte.withValues(
        alpha: (alfaTinte * 1.08).clamp(0.24, 0.72),
      );
      final brilloSuperior = Color.alphaBlend(
        Colors.white.withValues(alpha: (reflejoAlfa * 1.25).clamp(0.10, 0.26)),
        tinteBase,
      );
      final brilloInferior = Color.alphaBlend(
        Colors.white.withValues(alpha: (reflejoAlfa * 0.42).clamp(0.03, 0.10)),
        colorTinte.withValues(alpha: (alfaTinte * 0.96).clamp(0.20, 0.68)),
      );

      final decoracionOptica = BoxDecoration(
        shape: esCircular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: esCircular ? null : radioEfectivo,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.48, 1.0],
          colors: [brilloSuperior, tinteBase, brilloInferior],
        ),
        border: bordeEfectivo,
        boxShadow: sombras,
      );

      return DecoratedBox(
        decoration: decoracionOptica,
        child: _envolverRecorte(cajaContenido, radioEfectivo),
      );
    }

    // 2. MODO VIDRIO REAL GPU (Barra inferior y mini-reproductor: 1 solo blur ligero + TileMode.clamp)
    final sigma = config.sigmaBlur;
    final capaCristal = BackdropFilter(
      filter: ImageFilter.blur(
        sigmaX: sigma,
        sigmaY: sigma,
        tileMode: TileMode.clamp,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: esCircular ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: esCircular ? null : radioEfectivo,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(
                Colors.white.withValues(alpha: reflejoAlfa),
                colorTinte.withValues(alpha: alfaTinte),
              ),
              colorTinte.withValues(alpha: (alfaTinte * 0.92).clamp(0.16, 0.78)),
            ],
          ),
          border: bordeEfectivo,
        ),
        child: cajaContenido,
      ),
    );

    final Widget recortado = esCircular
        ? ClipOval(child: capaCristal)
        : (radioEfectivo == BorderRadius.zero
              ? ClipRect(child: capaCristal)
              : ClipRRect(borderRadius: radioEfectivo, child: capaCristal));

    final Widget conSombra = (sombras != null && sombras!.isNotEmpty)
        ? DecoratedBox(
            decoration: BoxDecoration(
              shape: esCircular ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: esCircular ? null : radioEfectivo,
              boxShadow: sombras,
            ),
            child: recortado,
          )
        : recortado;

    return aislarRepintado ? RepaintBoundary(child: conSombra) : conSombra;
  }

  @override
  Widget build(BuildContext context) {
    if (configOverride != null) {
      return _construirContenido(configOverride!, child);
    }

    return ValueListenableBuilder<ConfigGlassmorphism>(
      valueListenable: ServicioPreferencias.configGlassmorphismNotifier,
      child: child,
      builder: (context, config, contenido) {
        return _construirContenido(config, contenido ?? child);
      },
    );
  }
}
