import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constantes/colores_app.dart';
import '../modelos/modelo_config_boton_desbloqueo.dart';
import '../servicios/servicio_preferencias.dart';
import 'reproductor/boton_desbloqueo_flotante.dart';

/// Ventana emergente interactiva para personalizar el botón Glassmorphism de
/// desbloqueo del reproductor: presets predefinidos, estilo (con texto o solo
/// icono), tamaño (75%–145%) y posición perimetral (8 ubicaciones), con vista
/// previa 16:9 en vivo sincronizada con el color de acento activo.
class ModalBotonDesbloqueo extends StatefulWidget {
  const ModalBotonDesbloqueo({super.key});

  /// Muestra el diálogo interactivo de configuración del botón de desbloqueo.
  static Future<void> mostrar(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.62),
      builder: (_) => const ModalBotonDesbloqueo(),
    );
  }

  @override
  State<ModalBotonDesbloqueo> createState() => _ModalBotonDesbloqueoState();
}

class _ModalBotonDesbloqueoState extends State<ModalBotonDesbloqueo> {
  late ConfigBotonDesbloqueo _config;

  @override
  void initState() {
    super.initState();
    _config = ServicioPreferencias.configBotonDesbloqueoNotifier.value;
  }

  void _actualizarEnVivo(ConfigBotonDesbloqueo nueva) {
    final norm = nueva.normalizar();
    if (_config == norm) return;
    setState(() => _config = norm);
    ServicioPreferencias.configBotonDesbloqueoNotifier.value = norm;
  }

  void _confirmar(
    ConfigBotonDesbloqueo nueva, {
    bool emitirHaptico = true,
  }) {
    final norm = nueva.normalizar();
    if (emitirHaptico) {
      unawaited(HapticFeedback.selectionClick());
    }
    setState(() => _config = norm);
    unawaited(ServicioPreferencias.guardarConfigBotonDesbloqueo(norm));
  }

  void _restablecer() {
    unawaited(HapticFeedback.lightImpact());
    _confirmar(ConfigBotonDesbloqueo.porDefecto, emitirHaptico: false);
  }

  @override
  Widget build(BuildContext context) {
    final acento = ColoresApp.acentoPrimario;
    final esPorDefecto = _config == ConfigBotonDesbloqueo.porDefecto;
    final presetActivo = _config.presetCoincidente;

    final sliderTheme = SliderThemeData(
      trackHeight: 3.8,
      activeTrackColor: acento,
      inactiveTrackColor: Colors.white.withValues(alpha: 0.14),
      thumbColor: Colors.white,
      overlayColor: acento.withValues(alpha: 0.20),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7.2),
    );

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          unawaited(
            ServicioPreferencias.guardarConfigBotonDesbloqueo(_config),
          );
        }
      },
      child: Dialog(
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
              maxWidth: 396,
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
                            Icons.lock_open_rounded,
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
                              'Botón de desbloqueo',
                              style: TextStyle(
                                color: ColoresApp.textoPrincipal,
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.15,
                              ),
                            ),
                            SizedBox(height: 1),
                            Text(
                              'Cristal Glassmorphism, tamaño y posición',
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
                            ServicioPreferencias.guardarConfigBotonDesbloqueo(
                              _config,
                            ),
                          );
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Contenido desplazable
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 2. Vista previa interactiva 16:9
                          _VistaPreviaBotonDesbloqueo(config: _config),
                          const SizedBox(height: 12),

                          // 3. Presets predefinidos (ajustes por defecto)
                          _EncabezadoControlDesbloqueo(
                            titulo: 'Ajustes predefinidos',
                            valor: presetActivo?.etiqueta ?? 'Personalizado',
                          ),
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: ConfigBotonDesbloqueo.presets
                                .map((preset) {
                                  final activo = preset.config == _config;
                                  return _ChipOpcionDesbloqueo(
                                    etiqueta: preset.etiqueta,
                                    activo: activo,
                                    alPresionar: () =>
                                        _confirmar(preset.config),
                                  );
                                })
                                .toList(growable: false),
                          ),
                          const SizedBox(height: 12),

                          // 4. Estilo visual (Con texto vs Solo icono)
                          _EncabezadoControlDesbloqueo(
                            titulo: 'Estilo del botón',
                            valor: _config.estilo.etiqueta,
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              Expanded(
                                child: _BotonEstiloDesbloqueo(
                                  icono: Icons.lock_rounded,
                                  titulo: EstiloBotonDesbloqueo.capsula.etiqueta,
                                  activo:
                                      _config.estilo ==
                                      EstiloBotonDesbloqueo.capsula,
                                  alPresionar: () => _confirmar(
                                    _config.copiarCon(
                                      estilo: EstiloBotonDesbloqueo.capsula,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _BotonEstiloDesbloqueo(
                                  icono: Icons.crop_square_rounded,
                                  titulo:
                                      EstiloBotonDesbloqueo.compacto.etiqueta,
                                  activo:
                                      _config.estilo ==
                                      EstiloBotonDesbloqueo.compacto,
                                  alPresionar: () => _confirmar(
                                    _config.copiarCon(
                                      estilo: EstiloBotonDesbloqueo.compacto,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // 5. Tamaño (Slider + presets rápidos)
                          _EncabezadoControlDesbloqueo(
                            titulo: 'Tamaño',
                            valor:
                                '${_config.etiquetaTamano} · ${_config.porcentajeTamano}%',
                          ),
                          SliderTheme(
                            data: sliderTheme,
                            child: SizedBox(
                              height: 36,
                              child: Slider(
                                value: _config.escala,
                                min: ConfigBotonDesbloqueo.escalaMin,
                                max: ConfigBotonDesbloqueo.escalaMax,
                                divisions:
                                    ((ConfigBotonDesbloqueo.escalaMax -
                                                ConfigBotonDesbloqueo
                                                    .escalaMin) /
                                            ConfigBotonDesbloqueo.escalaPaso)
                                        .round(),
                                label: '${_config.porcentajeTamano}%',
                                onChanged: (val) => _actualizarEnVivo(
                                  _config.copiarCon(escala: val),
                                ),
                                onChangeEnd: (val) => _confirmar(
                                  _config.copiarCon(escala: val),
                                ),
                              ),
                            ),
                          ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: ConfigBotonDesbloqueo.presetsTamano
                                .map((preset) {
                                  final activo =
                                      (_config.escala - preset.escala).abs() <
                                      0.025;
                                  final pct = (preset.escala * 100).round();
                                  return _ChipOpcionDesbloqueo(
                                    etiqueta: '${preset.etiqueta} · $pct%',
                                    activo: activo,
                                    alPresionar: () => _confirmar(
                                      _config.copiarCon(escala: preset.escala),
                                    ),
                                  );
                                })
                                .toList(growable: false),
                          ),
                          const SizedBox(height: 14),

                          // 6. Posición perimetral en 8 puntos
                          _EncabezadoControlDesbloqueo(
                            titulo: 'Posición en pantalla',
                            valor: _config.posicion.etiqueta,
                          ),
                          const SizedBox(height: 7),
                          _SelectorPosicionPerimetro(
                            posicionActual: _config.posicion,
                            alSeleccionar: (pos) => _confirmar(
                              _config.copiarCon(posicion: pos),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 7. Pie fijo: Restablecer + Listo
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
                            ServicioPreferencias.guardarConfigBotonDesbloqueo(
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
      ),
    );
  }
}

class _EncabezadoControlDesbloqueo extends StatelessWidget {
  final String titulo;
  final String valor;

  const _EncabezadoControlDesbloqueo({
    required this.titulo,
    required this.valor,
  });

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
                fontSize: 11.2,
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

class _ChipOpcionDesbloqueo extends StatelessWidget {
  final String etiqueta;
  final bool activo;
  final VoidCallback alPresionar;

  const _ChipOpcionDesbloqueo({
    required this.etiqueta,
    required this.activo,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    final acento = ColoresApp.acentoPrimario;
    return Semantics(
      button: true,
      selected: activo,
      label: etiqueta,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: alPresionar,
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
            decoration: BoxDecoration(
              color: activo
                  ? acento.withValues(alpha: 0.22)
                  : Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: activo
                    ? acento.withValues(alpha: 0.68)
                    : Colors.white.withValues(alpha: 0.11),
                width: activo ? 1.1 : 0.8,
              ),
            ),
            child: Text(
              etiqueta,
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

class _BotonEstiloDesbloqueo extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final bool activo;
  final VoidCallback alPresionar;

  const _BotonEstiloDesbloqueo({
    required this.icono,
    required this.titulo,
    required this.activo,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    final acento = ColoresApp.acentoPrimario;
    return Semantics(
      button: true,
      selected: activo,
      label: titulo,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: alPresionar,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: activo
                  ? acento.withValues(alpha: 0.20)
                  : Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: activo
                    ? acento.withValues(alpha: 0.68)
                    : Colors.white.withValues(alpha: 0.10),
                width: activo ? 1.15 : 0.8,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 38),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icono,
                      size: 15,
                      color: activo ? acento : ColoresApp.textoSecundario,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: activo
                              ? Colors.white
                              : ColoresApp.textoSecundario,
                          fontSize: 12,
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

/// Selector visual 3×3 del perímetro de la pantalla (8 posiciones alrededor
/// del área central del video).
class _SelectorPosicionPerimetro extends StatelessWidget {
  final PosicionBotonDesbloqueo posicionActual;
  final ValueChanged<PosicionBotonDesbloqueo> alSeleccionar;

  const _SelectorPosicionPerimetro({
    required this.posicionActual,
    required this.alSeleccionar,
  });

  Widget _celda(PosicionBotonDesbloqueo pos, IconData icono) {
    return Expanded(
      child: _ChipPosicionPerimetro(
        posicion: pos,
        icono: icono,
        activo: posicionActual == pos,
        alPresionar: () => alSeleccionar(pos),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            _celda(
              PosicionBotonDesbloqueo.arribaIzquierda,
              Icons.north_west_rounded,
            ),
            const SizedBox(width: 6),
            _celda(PosicionBotonDesbloqueo.arribaCentro, Icons.north_rounded),
            const SizedBox(width: 6),
            _celda(
              PosicionBotonDesbloqueo.arribaDerecha,
              Icons.north_east_rounded,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            _celda(PosicionBotonDesbloqueo.centroIzquierda, Icons.west_rounded),
            const SizedBox(width: 6),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.025),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.06),
                    width: 0.8,
                  ),
                ),
                child: const SizedBox(
                  height: 36,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.play_arrow_rounded,
                        size: 14,
                        color: Colors.white24,
                      ),
                      SizedBox(width: 3),
                      Text(
                        'Video',
                        style: TextStyle(
                          color: Colors.white24,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            _celda(PosicionBotonDesbloqueo.centroDerecha, Icons.east_rounded),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            _celda(
              PosicionBotonDesbloqueo.abajoIzquierda,
              Icons.south_west_rounded,
            ),
            const SizedBox(width: 6),
            _celda(PosicionBotonDesbloqueo.abajoCentro, Icons.south_rounded),
            const SizedBox(width: 6),
            _celda(
              PosicionBotonDesbloqueo.abajoDerecha,
              Icons.south_east_rounded,
            ),
          ],
        ),
      ],
    );
  }
}

class _ChipPosicionPerimetro extends StatelessWidget {
  final PosicionBotonDesbloqueo posicion;
  final IconData icono;
  final bool activo;
  final VoidCallback alPresionar;

  const _ChipPosicionPerimetro({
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
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icono,
                      size: 13.5,
                      color: activo ? acento : ColoresApp.textoSecundario,
                    ),
                    const SizedBox(width: 3.5),
                    Flexible(
                      child: Text(
                        posicion.etiquetaCorta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: activo
                              ? Colors.white
                              : ColoresApp.textoSecundario,
                          fontSize: 10.8,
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

/// Escena 16:9 simulada en vivo que muestra el botón Glassmorphism real con su
/// borde del color de acento activo, escala y posición elegida.
class _VistaPreviaBotonDesbloqueo extends StatelessWidget {
  final ConfigBotonDesbloqueo config;

  const _VistaPreviaBotonDesbloqueo({required this.config});

  @override
  Widget build(BuildContext context) {
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);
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
                Color(0xFF1D3557),
                Color(0xFF3A86FF),
                Color(0xFF7209B7),
                Color(0xFF111827),
              ],
              stops: [0.0, 0.38, 0.72, 1.0],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Manchas suaves de luz para apreciar el acabado de cristal
              Positioned(
                top: 10,
                right: 34,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFFBE0B).withValues(alpha: 0.72),
                  ),
                  child: const SizedBox(width: 54, height: 54),
                ),
              ),
              Positioned(
                left: 22,
                bottom: 20,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF06D6A0).withValues(alpha: 0.68),
                  ),
                  child: const SizedBox(width: 64, height: 64),
                ),
              ),

              // Sello discreto de pantalla bloqueada en el centro
              const Center(
                child: Icon(
                  Icons.play_circle_outline_rounded,
                  color: Colors.white24,
                  size: 36,
                ),
              ),

              // Botón de desbloqueo real posicionado y escalado en vivo
              Padding(
                padding: const EdgeInsets.all(10),
                child: AnimatedAlign(
                  duration: sinAnimacion
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  alignment: alineacionParaPosicionBotonDesbloqueo(
                    config.posicion,
                  ),
                  child: BotonDesbloqueoFlotante(
                    config: config,
                    factorPreview: 0.72,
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
