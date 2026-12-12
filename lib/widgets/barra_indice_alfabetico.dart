import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constantes/colores_app.dart';
import '../servicios/servicio_preferencias.dart';

/// Utilidad pura y determinista para calcular letras iniciales y saltos de índice A-Z.
abstract final class IndiceAlfabeticoUtil {
  static const List<String> letrasAscendentes = <String>[
    '#',
    'A',
    'B',
    'C',
    'D',
    'E',
    'F',
    'G',
    'H',
    'I',
    'J',
    'K',
    'L',
    'M',
    'N',
    'O',
    'P',
    'Q',
    'R',
    'S',
    'T',
    'U',
    'V',
    'W',
    'X',
    'Y',
    'Z',
  ];

  static final List<String> letrasDescendentes = List<String>.unmodifiable(
    letrasAscendentes.reversed,
  );

  static const Map<String, String> _mapaDiacriticos = <String, String>{
    'Á': 'A',
    'À': 'A',
    'Â': 'A',
    'Ä': 'A',
    'Ã': 'A',
    'Å': 'A',
    'É': 'E',
    'È': 'E',
    'Ê': 'E',
    'Ë': 'E',
    'Í': 'I',
    'Ì': 'I',
    'Î': 'I',
    'Ï': 'I',
    'Ó': 'O',
    'Ò': 'O',
    'Ô': 'O',
    'Ö': 'O',
    'Õ': 'O',
    'Ú': 'U',
    'Ù': 'U',
    'Û': 'U',
    'Ü': 'U',
    'Ñ': 'N',
    'Ç': 'C',
  };

  static final RegExp _prefijoEtiquetas = RegExp(
    r'^(?:\[[^\]]*\]|\([^\)]*\)|\{[^\}]*\}|[\s\-_\."\' "'" r'])+',
  );

  /// Extrae la letra inicial normalizada (`A`–`Z` o `#`) ignorando etiquetas `[...]` y símbolos iniciales.
  static String obtenerLetraInicial(String texto) {
    final sinPrefijo = texto.trim().replaceFirst(_prefijoEtiquetas, '').trim();
    final limpio = sinPrefijo.isNotEmpty ? sinPrefijo : texto.trim();
    if (limpio.isEmpty) return '#';

    final upper = limpio[0].toUpperCase();
    final normalizada = _mapaDiacriticos[upper] ?? upper;
    final code = normalizada.codeUnitAt(0);
    if (code >= 65 && code <= 90) {
      return normalizada;
    }
    return '#';
  }

  /// Construye un mapa `{letra -> primerIndice}` para la lista dada.
  static Map<String, int> construirMapaIndices(List<String> nombres) {
    final mapa = <String, int>{};
    for (var i = 0; i < nombres.length; i++) {
      final letra = obtenerLetraInicial(nombres[i]);
      mapa.putIfAbsent(letra, () => i);
    }
    return mapa;
  }

  /// Encuentra el índice objetivo para [letra]. Si no hay elementos exactos con esa letra,
  /// busca la letra disponible más cercana para que el deslizamiento sea siempre continuo.
  static int? buscarIndiceCercano(
    String letra,
    Map<String, int> mapaIndices, {
    bool ordenInverso = false,
  }) {
    if (mapaIndices.isEmpty) return null;
    final directo = mapaIndices[letra];
    if (directo != null) return directo;

    final secuencia = ordenInverso ? letrasDescendentes : letrasAscendentes;
    final pos = secuencia.indexOf(letra);
    if (pos < 0) return mapaIndices.values.first;

    for (var delta = 1; delta < secuencia.length; delta++) {
      final adelante = pos + delta;
      if (adelante < secuencia.length) {
        final idx = mapaIndices[secuencia[adelante]];
        if (idx != null) return idx;
      }
      final atras = pos - delta;
      if (atras >= 0) {
        final idx = mapaIndices[secuencia[atras]];
        if (idx != null) return idx;
      }
    }
    return null;
  }
}

class _EstadoArrastreIndice {
  final String? letra;
  final double centroY;

  const _EstadoArrastreIndice({this.letra, this.centroY = 0.0});
}

/// Barra lateral alfabética A-Z ultrafluida (144Hz) con burbuja flotante y cero
/// reconstrucciones del listado subyacente. Activable/desactivable desde Ajustes.
class EnvoltorioBarraIndiceAlfabetico extends StatefulWidget {
  /// Lista de nombres visibles (carpetas o videos) en el mismo orden que el ScrollView.
  final List<String> nombres;

  /// Controlador del `ListView`, `GridView` o `CustomScrollView` a desplazar.
  final ScrollController scrollController;

  /// Calcula el offset vertical (en píxeles) al que debe saltar el índice dado.
  final double Function(int indice) calcularOffsetParaIndice;

  /// Si es `true` (ej. orden Z-A), invierte el riel a `Z..A #`.
  final bool ordenInverso;

  /// Cantidad mínima de elementos para mostrar la barra lateral.
  final int minimoElementos;

  /// Contenido desplazable envuelto por la barra.
  final Widget child;

  const EnvoltorioBarraIndiceAlfabetico({
    super.key,
    required this.nombres,
    required this.scrollController,
    required this.calcularOffsetParaIndice,
    required this.child,
    this.ordenInverso = false,
    this.minimoElementos = 4,
  });

  @override
  State<EnvoltorioBarraIndiceAlfabetico> createState() =>
      _EnvoltorioBarraIndiceAlfabeticoState();
}

class _EnvoltorioBarraIndiceAlfabeticoState
    extends State<EnvoltorioBarraIndiceAlfabetico> {
  final ValueNotifier<_EstadoArrastreIndice> _estadoArrastre = ValueNotifier(
    const _EstadoArrastreIndice(),
  );
  late Map<String, int> _mapaIndices;

  @override
  void initState() {
    super.initState();
    _mapaIndices = IndiceAlfabeticoUtil.construirMapaIndices(widget.nombres);
  }

  @override
  void didUpdateWidget(covariant EnvoltorioBarraIndiceAlfabetico oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.nombres, widget.nombres) ||
        oldWidget.nombres.length != widget.nombres.length) {
      _mapaIndices = IndiceAlfabeticoUtil.construirMapaIndices(widget.nombres);
    }
  }

  @override
  void dispose() {
    _estadoArrastre.dispose();
    super.dispose();
  }

  List<String> get _secuenciaLetras => widget.ordenInverso
      ? IndiceAlfabeticoUtil.letrasDescendentes
      : IndiceAlfabeticoUtil.letrasAscendentes;

  void _procesarPosicionY(double localY, double altoRiel) {
    if (altoRiel <= 0) return;
    final letras = _secuenciaLetras;
    final ratio = (localY / altoRiel).clamp(0.0, 0.9999);
    final idxLetra = (ratio * letras.length).floor().clamp(
      0,
      letras.length - 1,
    );
    final letra = letras[idxLetra];
    final anterior = _estadoArrastre.value.letra;

    _estadoArrastre.value = _EstadoArrastreIndice(
      letra: letra,
      centroY: localY.clamp(28.0, (altoRiel - 28.0).clamp(28.0, altoRiel)),
    );

    if (letra != anterior) {
      unawaited(HapticFeedback.selectionClick());
    }

    final indiceObjetivo = IndiceAlfabeticoUtil.buscarIndiceCercano(
      letra,
      _mapaIndices,
      ordenInverso: widget.ordenInverso,
    );
    if (indiceObjetivo == null || !widget.scrollController.hasClients) return;

    final maxExtent = widget.scrollController.position.maxScrollExtent;
    final offsetObjetivo = widget
        .calcularOffsetParaIndice(indiceObjetivo)
        .clamp(0.0, maxExtent);
    if ((widget.scrollController.offset - offsetObjetivo).abs() > 0.5) {
      widget.scrollController.jumpTo(offsetObjetivo);
    }
  }

  void _finalizarInteraccion() {
    if (_estadoArrastre.value.letra != null) {
      _estadoArrastre.value = const _EstadoArrastreIndice();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ServicioPreferencias.barraIndiceAlfabeticoNotifier,
      child: widget.child,
      builder: (context, habilitada, child) {
        final mostrarBarra =
            habilitada && widget.nombres.length >= widget.minimoElementos;
        if (!mostrarBarra) {
          return child!;
        }

        return Stack(
          fit: StackFit.expand,
          children: [
            child!,
            // Riel interactivo A-Z en el borde derecho (RepaintBoundary aislado)
            PositionedDirectional(
              end: 2,
              top: 6,
              bottom: 72,
              child: RepaintBoundary(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final altoDisponible = constraints.maxHeight;
                    if (altoDisponible < 120) {
                      return const SizedBox.shrink();
                    }

                    final letras = _secuenciaLetras;
                    // Si la pantalla es muy baja (horizontal), condensar etiquetas visuales
                    // manteniendo el mapeo completo de todas las 27 letras al arrastrar.
                    final pasoVisual = altoDisponible < 290 ? 2 : 1;

                    return SizedBox(
                      width: 28,
                      height: altoDisponible,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapDown: (d) => _procesarPosicionY(
                              d.localPosition.dy,
                              altoDisponible,
                            ),
                            onTapUp: (_) => _finalizarInteraccion(),
                            onTapCancel: _finalizarInteraccion,
                            onVerticalDragStart: (d) => _procesarPosicionY(
                              d.localPosition.dy,
                              altoDisponible,
                            ),
                            onVerticalDragUpdate: (d) => _procesarPosicionY(
                              d.localPosition.dy,
                              altoDisponible,
                            ),
                            onVerticalDragEnd: (_) => _finalizarInteraccion(),
                            onVerticalDragCancel: _finalizarInteraccion,
                            child: Semantics(
                              label: 'Índice alfabético A-Z',
                              hint:
                                  'Desliza verticalmente para saltar por letra',
                              child: Center(
                                child: ValueListenableBuilder<
                                  _EstadoArrastreIndice
                                >(
                                  valueListenable: _estadoArrastre,
                                  builder: (context, estado, _) {
                                    final arrastrando = estado.letra != null;
                                    return DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: arrastrando
                                            ? ColoresApp.fondoTarjetaElevada
                                                  .withValues(alpha: 0.90)
                                            : ColoresApp.fondoSecundario
                                                  .withValues(alpha: 0.52),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: arrastrando
                                              ? ColoresApp.acentoPrimario
                                                    .withValues(alpha: 0.55)
                                              : Colors.white.withValues(
                                                  alpha: 0.08,
                                                ),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: SizedBox(
                                        width: 22,
                                        height: altoDisponible,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 4,
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceEvenly,
                                            children: [
                                              for (
                                                var i = 0;
                                                i < letras.length;
                                                i += pasoVisual
                                              )
                                                _LetraRielIndice(
                                                  letra: letras[i],
                                                  disponible: _mapaIndices
                                                      .containsKey(letras[i]),
                                                  activa:
                                                      estado.letra == letras[i],
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                          // Burbuja flotante con la letra activa mientras se desliza
                          ValueListenableBuilder<_EstadoArrastreIndice>(
                            valueListenable: _estadoArrastre,
                            builder: (context, estado, _) {
                              if (estado.letra == null) {
                                return const SizedBox.shrink();
                              }
                              final topBurbuja = (estado.centroY - 28.0).clamp(
                                0.0,
                                (altoDisponible - 56.0).clamp(
                                  0.0,
                                  altoDisponible,
                                ),
                              );
                              return PositionedDirectional(
                                end: 40,
                                top: topBurbuja,
                                child: IgnorePointer(
                                  child: _BurbujaLetraActiva(
                                    letra: estado.letra!,
                                    tieneCoincidencia: _mapaIndices.containsKey(
                                      estado.letra,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LetraRielIndice extends StatelessWidget {
  final String letra;
  final bool disponible;
  final bool activa;

  const _LetraRielIndice({
    required this.letra,
    required this.disponible,
    required this.activa,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      letra,
      textAlign: TextAlign.center,
      maxLines: 1,
      style: TextStyle(
        fontSize: activa ? 10.5 : 9.0,
        height: 1.0,
        fontWeight: activa
            ? FontWeight.w900
            : (disponible ? FontWeight.w700 : FontWeight.w400),
        color: activa
            ? ColoresApp.acentoPrimario
            : (disponible
                  ? Colors.white.withValues(alpha: 0.85)
                  : Colors.white.withValues(alpha: 0.25)),
      ),
    );
  }
}

class _BurbujaLetraActiva extends StatelessWidget {
  final String letra;
  final bool tieneCoincidencia;

  const _BurbujaLetraActiva({
    required this.letra,
    required this.tieneCoincidencia,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ColoresApp.fondoTarjetaElevada.withValues(alpha: 0.96),
        shape: BoxShape.circle,
        border: Border.all(
          color: tieneCoincidencia
              ? ColoresApp.acentoPrimario
              : Colors.white.withValues(alpha: 0.35),
          width: 1.8,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0xAA000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: SizedBox(
        width: 56,
        height: 56,
        child: Center(
          child: Text(
            letra,
            style: TextStyle(
              color: tieneCoincidencia
                  ? Colors.white
                  : ColoresApp.textoSecundario,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
