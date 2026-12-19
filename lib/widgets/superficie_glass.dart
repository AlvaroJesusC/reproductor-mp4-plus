import 'dart:ui';

import 'package:flutter/material.dart';

import '../modelos/modelo_config_glassmorphism.dart';
import '../servicios/servicio_preferencias.dart';

/// Superficie reutilizable de **Glassmorphism** (vidrio esmerilado) optimizada
/// para pantallas de 60/120/144 Hz.
///
/// - Cuando el efecto está **desactivado** (por interruptor maestro o por
///   categoría de botón de reproductor), omite por completo `BackdropFilter` y
///   `Clip*`, dibujando únicamente un `DecoratedBox` ligero de coste mínimo.
/// - Cuando está **activo**, aísla el desenfoque gaussiano dentro de un
///   `RepaintBoundary` y acota `sigma` (`6.1–18.0`) con un tinte oscuro y un
///   reflejo diagonal sutil que conserva el contraste en modo OLED.
/// - Pasa [child] por el parámetro `child:` del `ValueListenableBuilder` para
///   no reconstruir iconos ni texto al arrastrar el slider de intensidad.
class SuperficieGlass extends StatelessWidget {
  final Widget child;
  final BorderRadiusGeometry? borderRadius;
  final bool esCircular;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;

  /// Si es `true`, obedece también el interruptor
  /// [ConfigGlassmorphism.aplicarEnBotonesReproductor].
  final bool esBotonReproductor;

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
        child: recortarContenido
            ? (esCircular
                  ? ClipOval(child: cajaContenido)
                  : ClipRRect(
                      borderRadius: radioEfectivo,
                      child: cajaContenido,
                    ))
            : cajaContenido,
      );
    }

    final sigma = config.sigmaBlur;
    final alfaTinte = (config.factorTinteFondo * multiplicadorTinte).clamp(
      0.14,
      0.78,
    );
    final bordeEfectivo =
        bordeActivo ??
        Border.all(
          color:
              colorBorde ?? Colors.white.withValues(alpha: config.opacidadBorde),
          width: grosorBorde,
        );
    final reflejoAlfa = config.opacidadReflejo;

    final capaCristal = BackdropFilter(
      filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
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
              colorTinte.withValues(alpha: (alfaTinte * 0.92).clamp(0.12, 0.78)),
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
