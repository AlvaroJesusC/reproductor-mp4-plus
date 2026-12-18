import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constantes/colores_app.dart';
import '../modelos/modelo_config_fondo_difuminado.dart';
import '../servicios/servicio_preferencias.dart';

/// Ventana emergente para activar/desactivar y calibrar en tiempo real la
/// intensidad del fondo difuminado (Modo Ambiente) en bordes horizontales
/// y verticales del reproductor.
class ModalFondoDifuminado extends StatefulWidget {
  const ModalFondoDifuminado({super.key});

  static Future<void> mostrar(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.62),
      builder: (_) => const ModalFondoDifuminado(),
    );
  }

  @override
  State<ModalFondoDifuminado> createState() => _ModalFondoDifuminadoState();
}

class _ModalFondoDifuminadoState extends State<ModalFondoDifuminado> {
  late ConfigFondoDifuminado _config;

  @override
  void initState() {
    super.initState();
    _config = ServicioPreferencias.configFondoDifuminadoNotifier.value;
  }

  void _actualizarVistaPrevia(ConfigFondoDifuminado nueva) {
    final norm = nueva.normalizar();
    if (_config == norm) return;
    setState(() => _config = norm);
    ServicioPreferencias.configFondoDifuminadoNotifier.value = norm;
  }

  void _confirmar(ConfigFondoDifuminado nueva, {bool emitirHaptico = true}) {
    final norm = nueva.normalizar();
    if (emitirHaptico) {
      unawaited(HapticFeedback.selectionClick());
    }
    setState(() => _config = norm);
    unawaited(ServicioPreferencias.guardarConfigFondoDifuminado(norm));
  }

  void _restablecer() {
    unawaited(HapticFeedback.lightImpact());
    _confirmar(ConfigFondoDifuminado.porDefecto, emitirHaptico: false);
  }

  @override
  Widget build(BuildContext context) {
    final esPorDefecto = _config == ConfigFondoDifuminado.porDefecto;
    final porcentaje = _config.porcentaje;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          unawaited(ServicioPreferencias.guardarConfigFondoDifuminado(_config));
        }
      },
      child: Dialog(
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
          constraints: const BoxConstraints(maxWidth: 390),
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
                        Icons.blur_on_rounded,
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
                            'Fondo difuminado',
                            style: TextStyle(
                              color: ColoresApp.textoPrincipal,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.15,
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            'Rellena los bordes negros en horizontal y vertical',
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
                          ServicioPreferencias.guardarConfigFondoDifuminado(
                            _config,
                          ),
                        );
                        Navigator.of(context).pop();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 2. Interruptor principal Activar / Desactivar
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: ColoresApp.fondoTarjeta,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.10),
                      width: 0.9,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () =>
                        _confirmar(_config.copyWith(activo: !_config.activo)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Activar fondo difuminado',
                                  style: TextStyle(
                                    color: ColoresApp.textoPrincipal,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Se acopla al hacer o bajar zoom',
                                  style: TextStyle(
                                    color: ColoresApp.textoSecundario,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _config.activo,
                            activeThumbColor: ColoresApp.acentoPrimario,
                            activeTrackColor: ColoresApp.acentoPrimario
                                .withValues(alpha: 0.35),
                            inactiveThumbColor: ColoresApp.textoSecundario,
                            inactiveTrackColor: ColoresApp.fondoSecundario,
                            onChanged: (valor) =>
                                _confirmar(_config.copyWith(activo: valor)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 3. Vista previa dual (Horizontal + Vertical)
                _VistaPreviaFondoDifuminado(config: _config),
                const SizedBox(height: 14),

                // 4. Control de intensidad del desenfoque
                AnimatedOpacity(
                  opacity: _config.activo ? 1.0 : 0.42,
                  duration: const Duration(milliseconds: 160),
                  child: IgnorePointer(
                    ignoring: !_config.activo,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Intensidad del desenfoque',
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
                                '${_config.etiquetaNivel} · $porcentaje%',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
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
                            inactiveTrackColor: Colors.white.withValues(
                              alpha: 0.14,
                            ),
                            thumbColor: Colors.white,
                            overlayColor: ColoresApp.acentoPrimario.withValues(
                              alpha: 0.22,
                            ),
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 8,
                            ),
                          ),
                          child: Slider(
                            value: _config.intensidad,
                            min: ConfigFondoDifuminado.intensidadMin,
                            max: ConfigFondoDifuminado.intensidadMax,
                            divisions: 17,
                            label: '$porcentaje%',
                            onChanged: (val) => _actualizarVistaPrevia(
                              _config.copyWith(intensidad: val),
                            ),
                            onChangeEnd: (val) => _confirmar(
                              _config.copyWith(intensidad: val),
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Más definido',
                                style: TextStyle(
                                  color: ColoresApp.textoSecundario,
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                'Más borroso',
                                style: TextStyle(
                                  color: ColoresApp.textoSecundario,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Presets rápidos
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: ConfigFondoDifuminado.presets.map((preset) {
                            final activo =
                                (_config.intensidad - preset.valor).abs() <
                                0.03;
                            return _ChipPresetDesenfoque(
                              etiqueta: preset.etiqueta,
                              porcentaje: (preset.valor * 100).round(),
                              activo: activo,
                              alPresionar: () => _confirmar(
                                _config.copyWith(intensidad: preset.valor),
                              ),
                            );
                          }).toList(growable: false),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 5. Pie con restablecer y listo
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
                          ServicioPreferencias.guardarConfigFondoDifuminado(
                            _config,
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
    ),
    );
  }
}

/// Vista previa dual en vivo (Horizontal con franjas laterales + Vertical con
/// franjas superior/inferior) para observar la intensidad real del desenfoque.
class _VistaPreviaFondoDifuminado extends StatelessWidget {
  final ConfigFondoDifuminado config;

  const _VistaPreviaFondoDifuminado({required this.config});

  @override
  Widget build(BuildContext context) {
    final sigmaPreview = 1.8 + (config.intensidad * 9.5);

    return SizedBox(
      height: 122,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Vista horizontal (laterales difuminados)
          Expanded(
            flex: 13,
            child: _MarcoPreviewOrientacion(
              etiqueta: 'Horizontal',
              config: config,
              sigmaPreview: sigmaPreview,
              esVertical: false,
            ),
          ),
          const SizedBox(width: 10),
          // Vista vertical (arriba y abajo difuminados)
          Expanded(
            flex: 7,
            child: _MarcoPreviewOrientacion(
              etiqueta: 'Vertical',
              config: config,
              sigmaPreview: sigmaPreview,
              esVertical: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _MarcoPreviewOrientacion extends StatelessWidget {
  final String etiqueta;
  final ConfigFondoDifuminado config;
  final double sigmaPreview;
  final bool esVertical;

  const _MarcoPreviewOrientacion({
    required this.etiqueta,
    required this.config,
    required this.sigmaPreview,
    required this.esVertical,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
          width: 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (config.activo) ...[
              ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: sigmaPreview,
                  sigmaY: sigmaPreview,
                  tileMode: TileMode.clamp,
                ),
                child: const _EscenaSimuladaPreview(),
              ),
              ColoredBox(
                color: Colors.black.withValues(alpha: config.opacidadScrim),
              ),
            ],
            // Cuadro nítido central del video
            Center(
              child: FractionallySizedBox(
                widthFactor: esVertical ? 1.0 : 0.62,
                heightFactor: esVertical ? 0.48 : 1.0,
                child: const _EscenaSimuladaPreview(),
              ),
            ),
            // Etiqueta discreta
            Positioned(
              left: 6,
              bottom: 6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Text(
                    etiqueta,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EscenaSimuladaPreview extends StatelessWidget {
  const _EscenaSimuladaPreview();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFE07A5F),
            Color(0xFFF2CC8F),
            Color(0xFF2A9D8F),
            Color(0xFF1D3557),
          ],
          stops: [0.0, 0.36, 0.70, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(
            alignment: const Alignment(-0.55, -0.35),
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFFE066).withValues(alpha: 0.88),
              ),
            ),
          ),
          Align(
            alignment: const Alignment(0.55, 0.45),
            child: Container(
              width: 44,
              height: 22,
              decoration: BoxDecoration(
                color: const Color(0xFFE63946).withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChipPresetDesenfoque extends StatelessWidget {
  final String etiqueta;
  final int porcentaje;
  final bool activo;
  final VoidCallback alPresionar;

  const _ChipPresetDesenfoque({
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
