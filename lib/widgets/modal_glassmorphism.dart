import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constantes/colores_app.dart';
import '../modelos/modelo_config_glassmorphism.dart';
import '../servicios/servicio_preferencias.dart';
import 'superficie_glass.dart';

/// Ventana emergente para activar/desactivar y calibrar en tiempo real el estilo
/// **Glassmorphism UI** (desenfoque, reflejo y borde de cristal) en el
/// mini-reproductor flotante y en los botones puntuales del reproductor.
class ModalGlassmorphism extends StatefulWidget {
  const ModalGlassmorphism({super.key});

  /// Muestra el diálogo interactivo de configuración Glassmorphism.
  static Future<void> mostrar(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.62),
      builder: (_) => const ModalGlassmorphism(),
    );
  }

  @override
  State<ModalGlassmorphism> createState() => _ModalGlassmorphismState();
}

class _ModalGlassmorphismState extends State<ModalGlassmorphism> {
  late ConfigGlassmorphism _config;

  @override
  void initState() {
    super.initState();
    _config = ServicioPreferencias.configGlassmorphismNotifier.value;
  }

  void _actualizarVistaPrevia(ConfigGlassmorphism nueva) {
    final norm = nueva.normalizar();
    if (_config == norm) return;
    setState(() => _config = norm);
    ServicioPreferencias.configGlassmorphismNotifier.value = norm;
  }

  void _confirmar(ConfigGlassmorphism nueva, {bool emitirHaptico = true}) {
    final norm = nueva.normalizar();
    if (emitirHaptico) {
      unawaited(HapticFeedback.selectionClick());
    }
    setState(() => _config = norm);
    unawaited(ServicioPreferencias.guardarConfigGlassmorphism(norm));
  }

  void _restablecer() {
    unawaited(HapticFeedback.lightImpact());
    _confirmar(ConfigGlassmorphism.porDefecto, emitirHaptico: false);
  }

  @override
  Widget build(BuildContext context) {
    final esPorDefecto = _config == ConfigGlassmorphism.porDefecto;
    final porcentaje = _config.porcentaje;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          unawaited(ServicioPreferencias.guardarConfigGlassmorphism(_config));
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
                          Icons.blur_circular_rounded,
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
                              'Glassmorphism UI',
                              style: TextStyle(
                                color: ColoresApp.textoPrincipal,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.15,
                              ),
                            ),
                            SizedBox(height: 1),
                            Text(
                              'Vidrio esmerilado ajustable y ligero',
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
                            ServicioPreferencias.guardarConfigGlassmorphism(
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
                  _CajaInterruptorGlass(
                    titulo: 'Activar efecto Glassmorphism',
                    subtitulo: _config.activo
                        ? (_config.desenfoqueRealGpu
                              ? 'Activo con desenfoque real GPU en barra y mini-reproductor'
                              : 'Cristal fluido 144 Hz (cero lag) en barra y mini-reproductor')
                        : 'Desactivado · Usa fondos sólidos/translúcidos',
                    valor: _config.activo,
                    alCambiar: (val) =>
                        _confirmar(_config.copyWith(activo: val)),
                  ),
                  const SizedBox(height: 8),

                  // 3. Sub-interruptor específico para botones del reproductor
                  Opacity(
                    opacity: _config.activo ? 1.0 : 0.45,
                    child: IgnorePointer(
                      ignoring: !_config.activo,
                      child: _CajaInterruptorGlass(
                        titulo: 'En botones del reproductor',
                        subtitulo: _config.aplicarEnBotonesReproductor
                            ? 'Cristal óptico 144 Hz sin lag en botones, cápsulas y OSD'
                            : 'Solo la barra inferior y el mini-reproductor usan cristal',
                        valor: _config.aplicarEnBotonesReproductor,
                        alCambiar: (val) => _confirmar(
                          _config.copyWith(aplicarEnBotonesReproductor: val),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // 3.5 Opción avanzada: desenfoque gaussiano real GPU (desactivado por defecto)
                  Opacity(
                    opacity: _config.activo ? 1.0 : 0.45,
                    child: IgnorePointer(
                      ignoring: !_config.activo,
                      child: _CajaInterruptorGlass(
                        titulo: 'Desenfoque real (GPU)',
                        subtitulo: _config.desenfoqueRealGpu
                            ? 'Blur gaussiano activo en barra y mini-reproductor (más carga GPU)'
                            : 'Desactivado (recomendado) · Máxima fluidez a 120/144 Hz',
                        valor: _config.desenfoqueRealGpu,
                        alCambiar: (val) => _confirmar(
                          _config.copyWith(desenfoqueRealGpu: val),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 4. Vista previa interactiva 16:9
                  _VistaPreviaGlass(config: _config),
                  const SizedBox(height: 14),

                  // 5. Slider de intensidad + presets
                  Opacity(
                    opacity: _config.activo ? 1.0 : 0.45,
                    child: IgnorePointer(
                      ignoring: !_config.activo,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Intensidad del cristal',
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
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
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
                              overlayColor: ColoresApp.acentoPrimario
                                  .withValues(alpha: 0.22),
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 8,
                              ),
                            ),
                            child: Slider(
                              value: _config.intensidad,
                              min: ConfigGlassmorphism.intensidadMin,
                              max: ConfigGlassmorphism.intensidadMax,
                              divisions: 17,
                              label: '$porcentaje%',
                              onChanged: (val) => _actualizarVistaPrevia(
                                _config.copyWith(intensidad: val),
                              ),
                              onChangeEnd: (val) =>
                                  _confirmar(_config.copyWith(intensidad: val)),
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Sutil',
                                  style: TextStyle(
                                    color: ColoresApp.textoSecundario,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  'Intenso',
                                  style: TextStyle(
                                    color: ColoresApp.textoSecundario,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 7,
                            runSpacing: 7,
                            children: ConfigGlassmorphism.presets
                                .map((preset) {
                                  final activo =
                                      (_config.intensidad - preset.valor)
                                          .abs() <
                                      0.03;
                                  return _ChipPresetGlass(
                                    etiqueta: preset.etiqueta,
                                    porcentaje: (preset.valor * 100).round(),
                                    activo: activo,
                                    alPresionar: () => _confirmar(
                                      _config.copyWith(
                                        intensidad: preset.valor,
                                      ),
                                    ),
                                  );
                                })
                                .toList(growable: false),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 6. Pie con restablecer y listo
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
                            ServicioPreferencias.guardarConfigGlassmorphism(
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

class _CajaInterruptorGlass extends StatelessWidget {
  final String titulo;
  final String subtitulo;
  final bool valor;
  final ValueChanged<bool> alCambiar;

  const _CajaInterruptorGlass({
    required this.titulo,
    required this.subtitulo,
    required this.valor,
    required this.alCambiar,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ColoresApp.fondoTarjeta,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
          width: 0.9,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => alCambiar(!valor),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 8, 9),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        titulo,
                        style: const TextStyle(
                          color: ColoresApp.textoPrincipal,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 1.5),
                      Text(
                        subtitulo,
                        style: const TextStyle(
                          color: ColoresApp.textoSecundario,
                          fontSize: 11,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: valor,
                  activeThumbColor: ColoresApp.acentoPrimario,
                  activeTrackColor: ColoresApp.acentoPrimario.withValues(
                    alpha: 0.35,
                  ),
                  inactiveThumbColor: ColoresApp.textoSecundario,
                  inactiveTrackColor: ColoresApp.fondoSecundario,
                  onChanged: alCambiar,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Escena 16:9 simulada con botones puntuales (Play, Saltar intro) y una
/// mini barra inferior flotante para comprobar el vidrio esmerilado en vivo.
class _VistaPreviaGlass extends StatelessWidget {
  final ConfigGlassmorphism config;

  const _VistaPreviaGlass({required this.config});

  @override
  Widget build(BuildContext context) {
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
                Color(0xFF3A86FF),
                Color(0xFFFF006E),
                Color(0xFF181E2B),
              ],
              stops: [0.0, 0.38, 0.72, 1.0],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Manchas de luz coloridas para que el desenfoque sea evidente
              Positioned(
                top: 12,
                right: 46,
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFFBE0B).withValues(alpha: 0.85),
                  ),
                ),
              ),
              Positioned(
                left: 24,
                bottom: 24,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF06D6A0).withValues(alpha: 0.78),
                  ),
                ),
              ),
              Positioned(
                right: -12,
                bottom: -18,
                child: Transform.rotate(
                  angle: 0.22,
                  child: Container(
                    width: 170,
                    height: 60,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.52),
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),

              // Botón Play central (obedece aplicarEnBotonesReproductor)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: SuperficieGlass(
                    configOverride: config,
                    esCircular: true,
                    esBotonReproductor: true,
                    aislarRepintado: false,
                    width: 48,
                    height: 48,
                    multiplicadorTinte: 0.82,
                    colorBorde: Colors.white.withValues(alpha: 0.82),
                    grosorBorde: 1.6,
                    colorRespaldo: Colors.black.withValues(alpha: 0.42),
                    bordeRespaldo: Border.all(
                      color: Colors.white.withValues(alpha: 0.85),
                      width: 1.8,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
              ),

              // Pastilla "Saltar intro" derecha (obedece aplicarEnBotonesReproductor)
              Positioned(
                top: 10,
                right: 10,
                child: SuperficieGlass(
                  configOverride: config,
                  borderRadius: BorderRadius.circular(9),
                  esBotonReproductor: true,
                  aislarRepintado: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  colorBorde: ColoresApp.acentoPrimario.withValues(alpha: 0.85),
                  grosorBorde: 1.1,
                  colorRespaldo: const Color(0xDB0A0D14),
                  bordeRespaldo: Border.all(
                    color: ColoresApp.acentoPrimario.withValues(alpha: 0.85),
                    width: 1.1,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Saltar intro',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.fast_forward_rounded,
                        color: ColoresApp.acentoPrimario,
                        size: 11,
                      ),
                    ],
                  ),
                ),
              ),

              // Mini-reproductor flotante inferior (obedece solo interruptor maestro)
              Positioned(
                left: 10,
                right: 10,
                bottom: 9,
                child: SuperficieGlass(
                  configOverride: config,
                  borderRadius: BorderRadius.circular(10),
                  esBotonReproductor: false,
                  aislarRepintado: false,
                  colorTinte: ColoresApp.fondoTarjeta,
                  multiplicadorTinte: 1.15,
                  colorRespaldo: ColoresApp.fondoTarjeta,
                  bordeRespaldo: Border.all(
                    color: Colors.white.withValues(alpha: 0.13),
                    width: 0.9,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 16,
                        decoration: BoxDecoration(
                          color: ColoresApp.acentoPrimario.withValues(
                            alpha: 0.65,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 7),
                      const Expanded(
                        child: Text(
                          'Barra y mini-reproductor',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.pause_rounded,
                        color: Colors.white,
                        size: 14,
                      ),
                    ],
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

class _ChipPresetGlass extends StatelessWidget {
  final String etiqueta;
  final int porcentaje;
  final bool activo;
  final VoidCallback alPresionar;

  const _ChipPresetGlass({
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
