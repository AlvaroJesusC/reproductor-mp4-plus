import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';

import '../../modelos/modelo_estilo_subtitulos.dart';

/// Capa dedicada y aislada para renderizar subtítulos en tiempo real a 144Hz
/// directamente sobre el lienzo del video, respondiendo al instante a todos
/// los cambios de [EstiloSubtitulos] (tamaño, altura, color, fondo y contorno).
///
/// Reemplaza al `SubtitleView` interno de `media_kit_video` (que usa estilos
/// fijos y no reactualiza el padding dinámico al editar) manteniendo cero
/// reconstrucciones del reproductor principal.
class CapaSubtitulosEstilizados extends StatefulWidget {
  /// Instancia del reproductor (puede ser `null` si se pasa [lineasEstaticas] en tests).
  final Player? reproductor;

  /// Flujo alternativo de líneas de subtítulos (útil en pruebas sin `libmpv` nativo).
  final Stream<List<String>>? streamSubtitulos;

  /// Líneas iniciales o estáticas de subtítulos.
  final List<String> lineasIniciales;

  /// Preferencia reactiva del estilo actual.
  final ValueListenable<EstiloSubtitulos> estiloListenable;

  /// Preferencia reactiva que habilita o deshabilita el estilizado personalizado.
  final ValueListenable<bool> estilizadoActivoListenable;

  const CapaSubtitulosEstilizados({
    super.key,
    this.reproductor,
    this.streamSubtitulos,
    this.lineasIniciales = const <String>[],
    required this.estiloListenable,
    required this.estilizadoActivoListenable,
  });

  /// Calcula el tamaño base en píxeles lógicos según el viewport disponible.
  static double calcularTamanoFuente(Size viewport, double escala) {
    final ladoMenor = math.min(viewport.width, viewport.height);
    final base = (ladoMenor * 0.050).clamp(16.0, 26.0);
    return (base * escala).clamp(10.0, 52.0);
  }

  /// Calcula el desplazamiento desde el borde inferior según `posicionVertical` (`60..100`).
  /// - `100`: cerca del borde inferior (`~14 px`).
  /// - `60`: elevado en pantalla (`~40%` de la altura del video).
  static double calcularMargenInferior(double altoDisponible, int posicionVertical) {
    final pos = posicionVertical.clamp(
      EstiloSubtitulos.posicionMin,
      EstiloSubtitulos.posicionMax,
    );
    final fraccionSubida = ((100 - pos) / 100.0).clamp(0.0, 0.45);
    final margenBase = 14.0;
    final margenMaximo = math.max(margenBase, altoDisponible - 64.0);
    return (margenBase + (altoDisponible * fraccionSubida)).clamp(
      margenBase,
      margenMaximo,
    );
  }

  @override
  State<CapaSubtitulosEstilizados> createState() =>
      _CapaSubtitulosEstilizadosState();
}

class _CapaSubtitulosEstilizadosState extends State<CapaSubtitulosEstilizados> {
  StreamSubscription<List<String>>? _subscripcion;
  late List<String> _lineas;

  @override
  void initState() {
    super.initState();
    _lineas = widget.reproductor?.state.subtitle ?? widget.lineasIniciales;
    _conectarStream();
  }

  @override
  void didUpdateWidget(covariant CapaSubtitulosEstilizados oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.reproductor, widget.reproductor) ||
        !identical(oldWidget.streamSubtitulos, widget.streamSubtitulos)) {
      _subscripcion?.cancel();
      _lineas = widget.reproductor?.state.subtitle ?? widget.lineasIniciales;
      _conectarStream();
    } else if (widget.reproductor == null &&
        widget.streamSubtitulos == null &&
        !listEquals(oldWidget.lineasIniciales, widget.lineasIniciales)) {
      _lineas = widget.lineasIniciales;
    }
  }

  void _conectarStream() {
    final fuente =
        widget.streamSubtitulos ?? widget.reproductor?.stream.subtitle;
    if (fuente == null) return;
    _subscripcion = fuente.listen((nuevasLineas) {
      if (!mounted) return;
      if (listEquals(_lineas, nuevasLineas)) return;
      setState(() {
        _lineas = nuevasLineas;
      });
    });
  }

  @override
  void dispose() {
    _subscripcion?.cancel();
    super.dispose();
  }

  String _textoLimpio() {
    final buffer = <String>[];
    for (final linea in _lineas) {
      final limpia = linea.trim();
      if (limpia.isNotEmpty) {
        buffer.add(limpia);
      }
    }
    return buffer.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final texto = _textoLimpio();
    if (texto.isEmpty) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: RepaintBoundary(
        child: ValueListenableBuilder<bool>(
          valueListenable: widget.estilizadoActivoListenable,
          builder: (context, estilizadoActivo, _) {
            return ValueListenableBuilder<EstiloSubtitulos>(
              valueListenable: widget.estiloListenable,
              builder: (context, estiloGuardado, _) {
                final estilo = estilizadoActivo
                    ? estiloGuardado.normalizar()
                    : EstiloSubtitulos.porDefecto;

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final tamanoFuente =
                        CapaSubtitulosEstilizados.calcularTamanoFuente(
                          constraints.biggest,
                          estilo.escala,
                        );
                    final margenInferior =
                        CapaSubtitulosEstilizados.calcularMargenInferior(
                          constraints.maxHeight,
                          estilo.posicionVertical,
                        );

                    return Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          18,
                          12,
                          18,
                          margenInferior,
                        ),
                        child: TextoSubtituloEstilizado(
                          texto: texto,
                          estilo: estilo,
                          tamanoFuente: tamanoFuente,
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Renderiza una línea o bloque de subtítulo con contorno vectorial real,
/// caja de fondo semitransparente opcional y color/tamaño en tiempo real.
class TextoSubtituloEstilizado extends StatelessWidget {
  final String texto;
  final EstiloSubtitulos estilo;
  final double tamanoFuente;

  const TextoSubtituloEstilizado({
    super.key,
    required this.texto,
    required this.estilo,
    required this.tamanoFuente,
  });

  @override
  Widget build(BuildContext context) {
    final tieneFondo = estilo.opacidadFondo > 0.01;
    final tieneContorno = estilo.grosorBorde > 0.05;
    final colorRelleno = estilo.colorTexto;

    final estiloBase = TextStyle(
      fontSize: tamanoFuente,
      height: 1.30,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.15,
    );

    final Widget contenidoTexto = tieneContorno
        ? Stack(
            alignment: Alignment.center,
            children: [
              Text(
                texto,
                textAlign: TextAlign.center,
                style: estiloBase.copyWith(
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = (estilo.grosorBorde * 1.75).clamp(0.8, 8.0)
                    ..strokeJoin = StrokeJoin.round
                    ..color = Colors.black.withValues(alpha: 0.94),
                ),
              ),
              Text(
                texto,
                textAlign: TextAlign.center,
                style: estiloBase.copyWith(
                  color: colorRelleno,
                  shadows: const [
                    Shadow(
                      color: Color(0x99000000),
                      blurRadius: 4,
                      offset: Offset(0, 1.5),
                    ),
                  ],
                ),
              ),
            ],
          )
        : Text(
            texto,
            textAlign: TextAlign.center,
            style: estiloBase.copyWith(
              color: colorRelleno,
              shadows: tieneFondo
                  ? null
                  : const [
                      Shadow(
                        color: Color(0xAA000000),
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ],
            ),
          );

    if (!tieneFondo) {
      return contenidoTexto;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(
          alpha: estilo.opacidadFondo.clamp(0.0, 0.90),
        ),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: contenidoTexto,
      ),
    );
  }
}
