import 'dart:ui';

import 'package:flutter/material.dart';

import '../modelos/modelo_config_glassmorphism.dart';
import '../servicios/servicio_preferencias.dart';

/// Superficie reutilizable de **Glassmorphism** optimizada para fluidez real
/// de 60/120/144 Hz sin caídas de FPS ni artefactos en Android.
///
/// - **Desactivado:** pinta únicamente un `DecoratedBox` de respaldo sin
///   `BackdropFilter` ni capas extra.
/// - **Cristal fluido 144 Hz (por defecto):** usa un único `DecoratedBox` con
///   translucidez calibrada, gradiente especular de cristal y borde luminoso
///   (**0 `BackdropFilter`**, **0 cortes de render pass GPU** y sin recortes
///   redundantes en botones del reproductor).
/// - **Desenfoque real GPU (opcional, solo barra/mini-reproductor):** cuando
///   [ConfigGlassmorphism.desenfoqueRealGpu] está activado explícitamente,
///   monta `BackdropFilter` con `sigma` ligero (`2.9–8.0`) y `TileMode.clamp`.
class SuperficieGlass extends StatelessWidget {
  final Widget child;
  final BorderRadiusGeometry? borderRadius;
  final bool esCircular;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;

  /// Si es `true`, obedece [ConfigGlassmorphism.aplicarEnBotonesReproductor] y
  /// nunca monta `BackdropFilter` para evitar lag y parpadeos al desvanecer
  /// controles sobre la textura de video.
  final bool esBotonReproductor;

  /// Permite forzar o desactivar explícitamente el `BackdropFilter` real.
  /// Si es `null`, sigue [ConfigGlassmorphism.usaBlurRealPara].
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

  /// Conservado por compatibilidad; en modo óptico no se crean capas extra.
  final bool aislarRepintado;

  /// Si es `true`, recorta el contenido al `borderRadius` cuando es necesario
  /// (p. ej. el mini-reproductor con barra de progreso inferior). En botones del
  /// reproductor se omite el recorte extra para evitar máscaras GPU innecesarias.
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

  Widget _envolverRecorteSiNecesario(
    Widget contenido,
    BorderRadiusGeometry radioEfectivo,
  ) {
    if (!recortarContenido || esBotonReproductor) return contenido;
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
        child: _envolverRecorteSiNecesario(cajaContenido, radioEfectivo),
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
      0.82,
    );
    final reflejoAlfa = config.opacidadReflejo;
    final aplicarBlurReal =
        usarBlurReal ??
        config.usaBlurRealPara(esBotonReproductor: esBotonReproductor);

    // 1. CRISTAL ÓPTICO FLUIDO 144 Hz (0 BackdropFilter, 0 cortes de render pass GPU)
    if (!aplicarBlurReal) {
      final esBarraSinRadio = !esCircular && radioEfectivo == BorderRadius.zero;
      final LinearGradient gradienteOptico;
      if (esBarraSinRadio) {
        // Barra inferior translúcida esmerilada: brillo suave arriba + cuerpo oscuro legible
        final alfaSuperior = (0.68 + (config.intensidad * 0.14)).clamp(
          0.66,
          0.84,
        );
        final alfaInferior = (0.82 + (config.intensidad * 0.10)).clamp(
          0.80,
          0.93,
        );
        gradienteOptico = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.36, 1.0],
          colors: [
            Color.alphaBlend(
              Colors.white.withValues(
                alpha: (reflejoAlfa * 0.85).clamp(0.06, 0.16),
              ),
              colorTinte.withValues(alpha: alfaSuperior),
            ),
            colorTinte.withValues(alpha: ((alfaSuperior + alfaInferior) / 2)),
            colorTinte.withValues(alpha: alfaInferior),
          ],
        );
      } else {
        final tinteBase = colorTinte.withValues(
          alpha: (alfaTinte * 1.08).clamp(0.26, 0.78),
        );
        final brilloSuperior = Color.alphaBlend(
          Colors.white.withValues(
            alpha: (reflejoAlfa * 1.25).clamp(0.10, 0.26),
          ),
          tinteBase,
        );
        final brilloInferior = Color.alphaBlend(
          Colors.white.withValues(
            alpha: (reflejoAlfa * 0.42).clamp(0.03, 0.10),
          ),
          colorTinte.withValues(alpha: (alfaTinte * 0.96).clamp(0.22, 0.74)),
        );
        gradienteOptico = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.48, 1.0],
          colors: [brilloSuperior, tinteBase, brilloInferior],
        );
      }

      final decoracionOptica = BoxDecoration(
        shape: esCircular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: esCircular ? null : radioEfectivo,
        gradient: gradienteOptico,
        border: bordeEfectivo,
        boxShadow: sombras,
      );

      return DecoratedBox(
        decoration: decoracionOptica,
        child: _envolverRecorteSiNecesario(cajaContenido, radioEfectivo),
      );
    }

    // 2. DESENFOQUE REAL GPU (opt-in explícito, solo barra/mini-reproductor)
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

    if (sombras != null && sombras!.isNotEmpty) {
      return DecoratedBox(
        decoration: BoxDecoration(
          shape: esCircular ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: esCircular ? null : radioEfectivo,
          boxShadow: sombras,
        ),
        child: recortado,
      );
    }
    return recortado;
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
