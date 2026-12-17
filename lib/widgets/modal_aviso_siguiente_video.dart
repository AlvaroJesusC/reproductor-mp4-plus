import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constantes/colores_app.dart';
import '../modelos/modelo_aviso_siguiente_video.dart';
import '../servicios/servicio_preferencias.dart';

/// Ventana emergente dedicada para configurar el mini aviso "A continuación":
/// tiempo restante antes de aparecer, posición en esquina, cantidad de frames
/// aleatorios e intervalo de transición entre frames, con vista previa 16:9 en vivo.
class ModalAvisoSiguienteVideo extends StatefulWidget {
  const ModalAvisoSiguienteVideo({super.key});

  /// Muestra la ventana emergente de configuración del aviso "A continuación".
  static Future<void> mostrar(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.62),
      builder: (_) => const ModalAvisoSiguienteVideo(),
    );
  }

  @override
  State<ModalAvisoSiguienteVideo> createState() =>
      _ModalAvisoSiguienteVideoState();
}

class _ModalAvisoSiguienteVideoState extends State<ModalAvisoSiguienteVideo> {
  late ConfigAvisoSiguienteVideo _config;

  @override
  void initState() {
    super.initState();
    _config = ServicioPreferencias.configAvisoSiguienteNotifier.value;
  }

  void _actualizarEnVivo(ConfigAvisoSiguienteVideo nueva) {
    final norm = nueva.normalizar();
    if (_config == norm) return;
    setState(() => _config = norm);
    ServicioPreferencias.configAvisoSiguienteNotifier.value = norm;
  }

  void _confirmar(
    ConfigAvisoSiguienteVideo nueva, {
    bool emitirHaptico = true,
  }) {
    final norm = nueva.normalizar();
    if (emitirHaptico) {
      unawaited(HapticFeedback.selectionClick());
    }
    setState(() => _config = norm);
    unawaited(ServicioPreferencias.guardarConfigAvisoSiguiente(norm));
  }

  void _restablecer() {
    unawaited(HapticFeedback.lightImpact());
    _confirmar(ConfigAvisoSiguienteVideo.porDefecto, emitirHaptico: false);
  }

  @override
  Widget build(BuildContext context) {
    final acento = ColoresApp.acentoPrimario;
    final esPorDefecto = _config == ConfigAvisoSiguienteVideo.porDefecto;
    final sliderTheme = SliderThemeData(
      trackHeight: 3.6,
      activeTrackColor: acento,
      inactiveTrackColor: Colors.white.withValues(alpha: 0.14),
      thumbColor: Colors.white,
      overlayColor: acento.withValues(alpha: 0.20),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7.0),
    );

    return Dialog(
      backgroundColor: ColoresApp.fondoSecundario,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: Colors.white.withValues(alpha: 0.14),
          width: 1.0,
        ),
      ),
      child: RepaintBoundary(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 392,
            maxHeight: MediaQuery.sizeOf(context).height * 0.88,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Encabezado fijo
                Row(
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: acento.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(7),
                        child: Icon(
                          Icons.next_plan_outlined,
                          color: acento,
                          size: 19,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Aviso "A continuación"',
                            style: TextStyle(
                              color: ColoresApp.textoPrincipal,
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.15,
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            'Mini vista previa animada del siguiente video',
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
                          ServicioPreferencias.guardarConfigAvisoSiguiente(
                            _config,
                          ),
                        );
                        Navigator.of(context).pop();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Contenido desplazable si la ventana es muy baja (ej. horizontal)
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 2. Vista previa interactiva 16:9
                        _VistaPreviaAvisoSiguiente(config: _config),
                        const SizedBox(height: 10),

                        // 3. Interruptor activar / desactivar
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: ColoresApp.fondoTarjeta,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.08),
                              width: 0.85,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _confirmar(
                              _config.copiarCon(activo: !_config.activo),
                            ),
                            child: Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                12,
                                3,
                                6,
                                3,
                              ),
                              child: Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Mostrar aviso antes de finalizar',
                                      style: TextStyle(
                                        color: ColoresApp.textoPrincipal,
                                        fontSize: 12.8,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Switch(
                                    value: _config.activo,
                                    activeThumbColor: acento,
                                    activeTrackColor: acento.withValues(
                                      alpha: 0.35,
                                    ),
                                    inactiveThumbColor:
                                        ColoresApp.textoSecundario,
                                    inactiveTrackColor:
                                        ColoresApp.fondoSecundario,
                                    onChanged: (valor) => _confirmar(
                                      _config.copiarCon(activo: valor),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // 4. Controles detallados (atenuados cuando está desactivado)
                        IgnorePointer(
                          ignoring: !_config.activo,
                          child: AnimatedOpacity(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 160),
                            opacity: _config.activo ? 1.0 : 0.42,
                            child: SliderTheme(
                              data: sliderTheme,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // 4.1 Tiempo antes de finalizar
                                  _EncabezadoControlModal(
                                    titulo: 'Aparecer faltando',
                                    valor: _config.etiquetaTiempoAntes,
                                  ),
                                  SizedBox(
                                    height: 34,
                                    child: Slider(
                                      value: _config.segundosAntesDelFinal
                                          .toDouble(),
                                      min: ConfigAvisoSiguienteVideo
                                          .segundosAntesMin
                                          .toDouble(),
                                      max: ConfigAvisoSiguienteVideo
                                          .segundosAntesMax
                                          .toDouble(),
                                      divisions:
                                          (ConfigAvisoSiguienteVideo
                                                  .segundosAntesMax -
                                              ConfigAvisoSiguienteVideo
                                                  .segundosAntesMin) ~/
                                          ConfigAvisoSiguienteVideo
                                              .segundosAntesPaso,
                                      label: _config.etiquetaTiempoAntes,
                                      onChanged: (v) => _actualizarEnVivo(
                                        _config.copiarCon(
                                          segundosAntesDelFinal: v.round(),
                                        ),
                                      ),
                                      onChangeEnd: (v) => _confirmar(
                                        _config.copiarCon(
                                          segundosAntesDelFinal: v.round(),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),

                                  // 4.2 Posición en las 4 esquinas
                                  _EncabezadoControlModal(
                                    titulo: 'Posición en pantalla',
                                    valor: _config.posicion.etiqueta,
                                  ),
                                  const SizedBox(height: 6),
                                  _SelectorPosicionEsquinas(
                                    posicionActual: _config.posicion,
                                    alSeleccionar: (pos) => _confirmar(
                                      _config.copiarCon(posicion: pos),
                                    ),
                                  ),
                                  const SizedBox(height: 10),

                                  // 4.3 Cantidad de frames aleatorios
                                  _EncabezadoControlModal(
                                    titulo: 'Frames aleatorios',
                                    valor: '${_config.cantidadFrames} imágenes',
                                  ),
                                  SizedBox(
                                    height: 34,
                                    child: Slider(
                                      value: _config.cantidadFrames.toDouble(),
                                      min: ConfigAvisoSiguienteVideo.framesMin
                                          .toDouble(),
                                      max: ConfigAvisoSiguienteVideo.framesMax
                                          .toDouble(),
                                      divisions:
                                          ConfigAvisoSiguienteVideo.framesMax -
                                          ConfigAvisoSiguienteVideo.framesMin,
                                      label: '${_config.cantidadFrames}',
                                      onChanged: (v) => _actualizarEnVivo(
                                        _config.copiarCon(
                                          cantidadFrames: v.round(),
                                        ),
                                      ),
                                      onChangeEnd: (v) => _confirmar(
                                        _config.copiarCon(
                                          cantidadFrames: v.round(),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),

                                  // 4.4 Duración por cada frame
                                  _EncabezadoControlModal(
                                    titulo: 'Transición entre frames',
                                    valor: _config.etiquetaSegundosPorFrame,
                                  ),
                                  SizedBox(
                                    height: 34,
                                    child: Slider(
                                      value: _config.segundosPorFrame,
                                      min: ConfigAvisoSiguienteVideo
                                          .segundosPorFrameMin,
                                      max: ConfigAvisoSiguienteVideo
                                          .segundosPorFrameMax,
                                      divisions:
                                          ((ConfigAvisoSiguienteVideo
                                                      .segundosPorFrameMax -
                                                  ConfigAvisoSiguienteVideo
                                                      .segundosPorFrameMin) /
                                              ConfigAvisoSiguienteVideo
                                                  .segundosPorFramePaso)
                                              .round(),
                                      label: _config.etiquetaSegundosPorFrame,
                                      onChanged: (v) => _actualizarEnVivo(
                                        _config.copiarCon(segundosPorFrame: v),
                                      ),
                                      onChangeEnd: (v) => _confirmar(
                                        _config.copiarCon(segundosPorFrame: v),
                                      ),
                                    ),
                                  ),

                                  // Resumen automático de duración total del aviso
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      'Duración del aviso: ${_config.etiquetaDuracionTotal} '
                                      '(${_config.cantidadFrames} frames × '
                                      '${_config.etiquetaSegundosPorFrame} + '
                                      '${ConfigAvisoSiguienteVideo.segundosCierreFinal} s de cierre)',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: ColoresApp.textoSecundario,
                                        fontSize: 10.8,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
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
                const SizedBox(height: 10),

                // 5. Pie fijo: Restablecer + Listo siempre accesibles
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
                          ServicioPreferencias.guardarConfigAvisoSiguiente(
                            _config,
                          ),
                        );
                        Navigator.of(context).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: acento,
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

class _EncabezadoControlModal extends StatelessWidget {
  final String titulo;
  final String valor;

  const _EncabezadoControlModal({required this.titulo, required this.valor});

  @override
  Widget build(BuildContext context) {
    final acento = ColoresApp.acentoPrimario;
    return Row(
      children: [
        Expanded(
          child: Text(
            titulo,
            style: const TextStyle(
              color: ColoresApp.textoPrincipal,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: acento.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: acento.withValues(alpha: 0.42),
              width: 0.85,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
            child: Text(
              valor,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SelectorPosicionEsquinas extends StatelessWidget {
  final PosicionAvisoSiguiente posicionActual;
  final ValueChanged<PosicionAvisoSiguiente> alSeleccionar;

  const _SelectorPosicionEsquinas({
    required this.posicionActual,
    required this.alSeleccionar,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _ChipPosicionEsquina(
                posicion: PosicionAvisoSiguiente.arribaIzquierda,
                icono: Icons.north_west_rounded,
                activo:
                    posicionActual == PosicionAvisoSiguiente.arribaIzquierda,
                alPresionar: () =>
                    alSeleccionar(PosicionAvisoSiguiente.arribaIzquierda),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _ChipPosicionEsquina(
                posicion: PosicionAvisoSiguiente.arribaDerecha,
                icono: Icons.north_east_rounded,
                activo: posicionActual == PosicionAvisoSiguiente.arribaDerecha,
                alPresionar: () =>
                    alSeleccionar(PosicionAvisoSiguiente.arribaDerecha),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _ChipPosicionEsquina(
                posicion: PosicionAvisoSiguiente.abajoIzquierda,
                icono: Icons.south_west_rounded,
                activo: posicionActual == PosicionAvisoSiguiente.abajoIzquierda,
                alPresionar: () =>
                    alSeleccionar(PosicionAvisoSiguiente.abajoIzquierda),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _ChipPosicionEsquina(
                posicion: PosicionAvisoSiguiente.abajoDerecha,
                icono: Icons.south_east_rounded,
                activo: posicionActual == PosicionAvisoSiguiente.abajoDerecha,
                alPresionar: () =>
                    alSeleccionar(PosicionAvisoSiguiente.abajoDerecha),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ChipPosicionEsquina extends StatelessWidget {
  final PosicionAvisoSiguiente posicion;
  final IconData icono;
  final bool activo;
  final VoidCallback alPresionar;

  const _ChipPosicionEsquina({
    required this.posicion,
    required this.icono,
    required this.activo,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    final acento = ColoresApp.acentoPrimario;
    return Semantics(
      button: true,
      selected: activo,
      label: posicion.etiquetaLarga,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: alPresionar,
          borderRadius: BorderRadius.circular(10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: activo
                  ? acento.withValues(alpha: 0.22)
                  : Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: activo
                    ? acento.withValues(alpha: 0.68)
                    : Colors.white.withValues(alpha: 0.10),
                width: activo ? 1.1 : 0.8,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icono,
                      size: 14,
                      color: activo ? acento : ColoresApp.textoSecundario,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        posicion.etiqueta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: activo
                              ? Colors.white
                              : ColoresApp.textoSecundario,
                          fontSize: 11.5,
                          fontWeight: activo
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Escena 16:9 simulada en vivo que muestra la posición elegida, la mini tarjeta
/// "A continuación" con su slideshow de ejemplo y la mini barra de duración inferior.
class _VistaPreviaAvisoSiguiente extends StatefulWidget {
  final ConfigAvisoSiguienteVideo config;

  const _VistaPreviaAvisoSiguiente({required this.config});

  @override
  State<_VistaPreviaAvisoSiguiente> createState() =>
      _VistaPreviaAvisoSiguienteState();
}

class _VistaPreviaAvisoSiguienteState
    extends State<_VistaPreviaAvisoSiguiente> {
  static const List<List<Color>> _escenasDemo = <List<Color>>[
    [Color(0xFF1D3557), Color(0xFF457B9D)],
    [Color(0xFF3C1642), Color(0xFF8338EC)],
    [Color(0xFF1B4332), Color(0xFF40916C)],
    [Color(0xFF6A040F), Color(0xFFD00000)],
  ];

  Timer? _timerDemo;
  int _indiceDemo = 0;

  @override
  void initState() {
    super.initState();
    _reiniciarTimerDemo();
  }

  @override
  void didUpdateWidget(covariant _VistaPreviaAvisoSiguiente oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.config.segundosPorFrame - widget.config.segundosPorFrame)
            .abs() >
        0.01) {
      _reiniciarTimerDemo();
    }
  }

  void _reiniciarTimerDemo() {
    _timerDemo?.cancel();
    _timerDemo = Timer.periodic(widget.config.duracionPorFrame, (_) {
      if (!mounted || !widget.config.activo) return;
      setState(() {
        _indiceDemo = (_indiceDemo + 1) % widget.config.cantidadFrames;
      });
    });
  }

  @override
  void dispose() {
    _timerDemo?.cancel();
    super.dispose();
  }

  Alignment _alineacionParaPosicion(PosicionAvisoSiguiente pos) =>
      switch (pos) {
        PosicionAvisoSiguiente.arribaDerecha => Alignment.topRight,
        PosicionAvisoSiguiente.arribaIzquierda => Alignment.topLeft,
        PosicionAvisoSiguiente.abajoDerecha => Alignment.bottomRight,
        PosicionAvisoSiguiente.abajoIzquierda => Alignment.bottomLeft,
      };

  @override
  Widget build(BuildContext context) {
    final acento = ColoresApp.acentoPrimario;
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);
    final frameActual = (_indiceDemo % widget.config.cantidadFrames) + 1;
    final coloresEscena = _escenasDemo[_indiceDemo % _escenasDemo.length];
    final progresoBarra = (1.0 - (frameActual / (widget.config.cantidadFrames + 1)))
        .clamp(0.12, 1.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: 1.0,
            ),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0F172A),
                Color(0xFF1E293B),
                Color(0xFF111827),
              ],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Indicador sutil de pantalla de video simulada
              const Center(
                child: Icon(
                  Icons.play_circle_outline_rounded,
                  color: Colors.white12,
                  size: 38,
                ),
              ),

              // Mini tarjeta "A continuación" posicionada dinámicamente
              AnimatedAlign(
                duration: sinAnimacion
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: _alineacionParaPosicion(widget.config.posicion),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: AnimatedOpacity(
                    duration: sinAnimacion
                        ? Duration.zero
                        : const Duration(milliseconds: 160),
                    opacity: widget.config.activo ? 1.0 : 0.25,
                    child: Container(
                      width: 112,
                      decoration: BoxDecoration(
                        color: const Color(0xE00A0D14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                          width: 0.8,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7.2),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(6, 3.5, 5, 2.5),
                              child: Row(
                                children: [
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: acento,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const SizedBox(width: 4, height: 4),
                                  ),
                                  const SizedBox(width: 3.5),
                                  Expanded(
                                    child: Text(
                                      'A CONTINUACIÓN',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: acento,
                                        fontSize: 6.8,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(5, 0, 5, 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4.5),
                                    child: AspectRatio(
                                      aspectRatio: 16 / 9,
                                      child: AnimatedContainer(
                                        duration: sinAnimacion
                                            ? Duration.zero
                                            : const Duration(milliseconds: 260),
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: coloresEscena,
                                          ),
                                        ),
                                        child: Align(
                                          alignment: Alignment.bottomRight,
                                          child: Container(
                                            margin: const EdgeInsets.all(2.5),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 3,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(
                                                alpha: 0.58,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(3),
                                            ),
                                            child: Text(
                                              '$frameActual/${widget.config.cantidadFrames}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 6.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  const Text(
                                    'Siguiente episodio',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 7.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Mini barra de duración inferior
                            SizedBox(
                              height: 2.5,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                ),
                                child: Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: FractionallySizedBox(
                                    widthFactor: progresoBarra,
                                    heightFactor: 1.0,
                                    child: ColoredBox(color: acento),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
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
