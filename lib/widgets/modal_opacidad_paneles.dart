import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constantes/colores_app.dart';
import '../servicios/servicio_preferencias.dart';

/// Ventana emergente para calibrar en tiempo real la opacidad del fondo de todos
/// los paneles de opciones del reproductor (ajuste de pantalla, pistas, capítulos,
/// velocidad, temporizador, sincronización, ajustes y playlist).
class ModalOpacidadPaneles extends StatefulWidget {
  const ModalOpacidadPaneles({super.key});

  static const List<({String etiqueta, double valor})> presets = [
    (etiqueta: 'Cristal', valor: 0.25),
    (etiqueta: 'Sutil', valor: 0.45),
    (etiqueta: 'Equilibrado', valor: 0.65),
    (etiqueta: 'Sólido', valor: 0.90),
  ];

  /// Muestra la ventana emergente de calibración de opacidad.
  static Future<void> mostrar(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.62),
      builder: (_) => const ModalOpacidadPaneles(),
    );
  }

  @override
  State<ModalOpacidadPaneles> createState() => _ModalOpacidadPanelesState();
}

class _ModalOpacidadPanelesState extends State<ModalOpacidadPaneles> {
  late double _opacidadActual;

  @override
  void initState() {
    super.initState();
    _opacidadActual = ServicioPreferencias.opacidadPanelesNotifier.value;
  }

  void _actualizarVistaPrevia(double nuevoValor) {
    final normalizada = ServicioPreferencias.normalizarOpacidadPaneles(
      nuevoValor,
    );
    if ((_opacidadActual - normalizada).abs() < 0.001) return;
    setState(() => _opacidadActual = normalizada);
    ServicioPreferencias.opacidadPanelesNotifier.value = normalizada;
  }

  void _confirmarOpacidad(double valor, {bool emitirHaptico = true}) {
    final normalizada = ServicioPreferencias.normalizarOpacidadPaneles(valor);
    if (emitirHaptico) {
      unawaited(HapticFeedback.selectionClick());
    }
    setState(() => _opacidadActual = normalizada);
    unawaited(ServicioPreferencias.guardarOpacidadPaneles(normalizada));
  }

  void _restablecer() {
    unawaited(HapticFeedback.lightImpact());
    _confirmarOpacidad(
      ServicioPreferencias.opacidadPanelesPorDefecto,
      emitirHaptico: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final porcentaje = (_opacidadActual * 100).round();
    final esPorDefecto =
        (_opacidadActual - ServicioPreferencias.opacidadPanelesPorDefecto)
            .abs() <
        0.015;

    return Dialog(
      backgroundColor: ColoresApp.fondoSecundario,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: Colors.white.withValues(alpha: 0.14),
          width: 1.0,
        ),
      ),
      child: RepaintBoundary(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Encabezado
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: ColoresApp.acentoPrimario.withValues(
                          alpha: 0.18,
                        ),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        Icons.opacity_rounded,
                        color: ColoresApp.acentoPrimario,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Opacidad de paneles',
                            style: TextStyle(
                              color: ColoresApp.textoPrincipal,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.15,
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            'Calibra la transparencia sobre el video',
                            style: TextStyle(
                              color: ColoresApp.textoSecundario,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white70,
                        size: 20,
                      ),
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Cerrar',
                      onPressed: () {
                        unawaited(
                          ServicioPreferencias.guardarOpacidadPaneles(
                            _opacidadActual,
                          ),
                        );
                        Navigator.of(context).pop();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 2. Vista previa interactiva de un video + panel lateral acoplado
                _VistaPreviaOpacidadVideo(opacidad: _opacidadActual),
                const SizedBox(height: 14),

                // 3. Indicador de porcentaje + Slider de precisión
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Opacidad del fondo',
                        style: TextStyle(
                          color: ColoresApp.textoPrincipal,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: ColoresApp.acentoPrimario.withValues(
                          alpha: 0.18,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: ColoresApp.acentoPrimario.withValues(
                            alpha: 0.45,
                          ),
                          width: 0.9,
                        ),
                      ),
                      child: Text(
                        '$porcentaje%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 4,
                    activeTrackColor: ColoresApp.acentoPrimario,
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.14),
                    thumbColor: Colors.white,
                    overlayColor: ColoresApp.acentoPrimario.withValues(
                      alpha: 0.22,
                    ),
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 8,
                    ),
                  ),
                  child: Slider(
                    value: _opacidadActual,
                    min: ServicioPreferencias.opacidadPanelesMin,
                    max: ServicioPreferencias.opacidadPanelesMax,
                    divisions: 16,
                    label: '$porcentaje%',
                    onChanged: _actualizarVistaPrevia,
                    onChangeEnd: (val) => _confirmarOpacidad(val),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Más transparente',
                        style: TextStyle(
                          color: ColoresApp.textoSecundario,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        'Más opaco',
                        style: TextStyle(
                          color: ColoresApp.textoSecundario,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 4. Ajustes rápidos (presets)
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: ModalOpacidadPaneles.presets.map((preset) {
                    final activo = (_opacidadActual - preset.valor).abs() < 0.03;
                    return _ChipPresetOpacidad(
                      etiqueta: preset.etiqueta,
                      porcentaje: (preset.valor * 100).round(),
                      activo: activo,
                      alPresionar: () => _confirmarOpacidad(preset.valor),
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: 16),

                // 5. Pie con restablecer y confirmar
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: esPorDefecto ? null : _restablecer,
                      icon: const Icon(Icons.restart_alt_rounded, size: 17),
                      label: const Text('Restablecer'),
                      style: TextButton.styleFrom(
                        foregroundColor: ColoresApp.textoSecundario,
                        disabledForegroundColor: Colors.white24,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                      ),
                    ),
                    const Spacer(),
                    ElevatedButton(
                      onPressed: () {
                        unawaited(
                          ServicioPreferencias.guardarOpacidadPaneles(
                            _opacidadActual,
                          ),
                        );
                        Navigator.of(context).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ColoresApp.acentoPrimario,
                        foregroundColor: ColoresApp.textoSobreAcento,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      child: const Text(
                        'Listo',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Escena de video simulada en 16:9 con un mini panel acoplado a la derecha
/// para visualizar en vivo cómo el nivel de opacidad afecta la visibilidad del video.
class _VistaPreviaOpacidadVideo extends StatelessWidget {
  final double opacidad;

  const _VistaPreviaOpacidadVideo({required this.opacidad});

  @override
  Widget build(BuildContext context) {
    final colorPanel = ServicioPreferencias.colorFondoPanelReproductor(
      opacidad,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: 1.0,
            ),
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1D3557),
                Color(0xFF457B9D),
                Color(0xFFE63946),
                Color(0xFF1B1F3B),
              ],
              stops: [0.0, 0.42, 0.76, 1.0],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Elementos visuales de la escena para notar claramente la transparencia
              Positioned(
                top: 14,
                right: 36,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFFD166).withValues(alpha: 0.82),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFFD166).withValues(alpha: 0.45),
                        blurRadius: 22,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: -18,
                bottom: -24,
                child: Transform.rotate(
                  angle: -0.22,
                  child: Container(
                    width: 190,
                    height: 70,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -12,
                bottom: -18,
                child: Transform.rotate(
                  angle: 0.18,
                  child: Container(
                    width: 170,
                    height: 62,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B).withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),

              // Etiqueta discreta de escena y subtítulo simulado en la parte izquierda
              const Positioned(
                top: 10,
                left: 10,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0x88000000),
                    borderRadius: BorderRadius.all(Radius.circular(6)),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    child: Text(
                      'Vista previa',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.62),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: const Text(
                    'Subtítulo de ejemplo',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),

              // Mini panel lateral acoplado con la opacidad real calibrada
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FractionallySizedBox(
                  widthFactor: 0.44,
                  heightFactor: 1.0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colorPanel,
                      borderRadius: const BorderRadiusDirectional.horizontal(
                        start: Radius.circular(12),
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                        width: 0.9,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.aspect_ratio_rounded,
                              color: ColoresApp.acentoPrimario,
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            const Expanded(
                              child: Text(
                                'Opciones',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        _FilaPreviewPanel(
                          texto: 'Ajustar (Fit)',
                          seleccionado: true,
                        ),
                        const SizedBox(height: 4),
                        const _FilaPreviewPanel(
                          texto: 'Rellenar',
                          seleccionado: false,
                        ),
                        const SizedBox(height: 4),
                        const _FilaPreviewPanel(
                          texto: '16:9',
                          seleccionado: false,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilaPreviewPanel extends StatelessWidget {
  final String texto;
  final bool seleccionado;

  const _FilaPreviewPanel({required this.texto, required this.seleccionado});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: seleccionado
            ? ColoresApp.acentoPrimario.withValues(alpha: 0.24)
            : Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: seleccionado
              ? ColoresApp.acentoPrimario.withValues(alpha: 0.65)
              : Colors.white.withValues(alpha: 0.10),
          width: 0.7,
        ),
      ),
      child: Row(
        children: [
          Icon(
            seleccionado
                ? Icons.check_circle_rounded
                : Icons.radio_button_off_rounded,
            size: 10,
            color: seleccionado ? ColoresApp.acentoPrimario : Colors.white54,
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              texto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: seleccionado ? Colors.white : ColoresApp.textoPrincipal,
                fontSize: 9.5,
                fontWeight: seleccionado ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChipPresetOpacidad extends StatelessWidget {
  final String etiqueta;
  final int porcentaje;
  final bool activo;
  final VoidCallback alPresionar;

  const _ChipPresetOpacidad({
    required this.etiqueta,
    required this.porcentaje,
    required this.activo,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: activo,
      label: '$etiqueta $porcentaje por ciento',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: alPresionar,
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: activo
                  ? ColoresApp.acentoPrimario.withValues(alpha: 0.20)
                  : Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: activo
                    ? ColoresApp.acentoPrimario.withValues(alpha: 0.65)
                    : Colors.white.withValues(alpha: 0.12),
                width: activo ? 1.1 : 0.8,
              ),
            ),
            child: Text(
              '$etiqueta · $porcentaje%',
              style: TextStyle(
                color: activo ? Colors.white : ColoresApp.textoSecundario,
                fontSize: 11.5,
                fontWeight: activo ? FontWeight.w700 : FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
