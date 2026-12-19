import 'dart:async';

import 'package:flutter/material.dart';
import '../../constantes/colores_app.dart';
import '../../modelos/modelo_opciones_reproduccion.dart';
import '../../modelos/modelo_video.dart';
import '../superficie_glass.dart';

/// Indicador flotante en pantalla (OSD) translúcido y no invasivo.
/// - Brillo / Modo Noche: Cápsula vertical animada en el lateral derecho (anti-obstrucción de mano).
/// - Volumen: Cápsula vertical animada en el lateral izquierdo (anti-obstrucción de mano).
/// - Salto rápido (+10s / -10s): Pastilla minimalista en el tercio derecho/izquierdo sin tapar el centro.
/// - Arrastre horizontal (Seek): Pastilla compacta superior central con tiempo objetivo.
class IndicadorGestoOSD extends StatefulWidget {
  final TipoGestoOSD tipoGesto;
  final double
  valor; // -1.0 a 1.0 para brillo (<0 es Modo Noche), 0.0 a 2.0 para volumen (>1.0 es Boost)
  final int diferenciaSegundos; // Para seek (+15s, -10s, +90s)
  final int posicionObjetivoMs; // Tiempo resultante
  final int duracionTotalMs;
  final bool esSaltoRapido;
  final double porcentajeZoom;
  final String etiquetaZoomEspecial;
  final String tituloCapitulo;
  final int indiceCapitulo;
  final int totalCapitulos;

  /// Ancho fijo de las cápsulas laterales (sin ensanchar).
  static const double anchoCapsulaLateral = 44.0;

  /// Calcula una altura proporcional y equilibrada para las barras laterales
  /// de volumen y brillo: claramente más largas que 180 px sin invadir bordes.
  static double calcularAlturaCapsulaLateral({
    required Size tamanoPantalla,
    required EdgeInsets paddingSeguro,
    required Orientation orientacion,
  }) {
    final alturaUtil = (tamanoPantalla.height -
            paddingSeguro.top -
            paddingSeguro.bottom)
        .clamp(160.0, double.infinity);

    if (orientacion == Orientation.landscape) {
      final techoSeguro = (alturaUtil * 0.76).clamp(150.0, 260.0);
      final objetivo = (alturaUtil * 0.58).clamp(214.0, 260.0);
      return objetivo > techoSeguro ? techoSeguro : objetivo;
    }

    final techoSeguro = (alturaUtil * 0.70).clamp(160.0, 276.0);
    final objetivo = (alturaUtil * 0.32).clamp(240.0, 276.0);
    return objetivo > techoSeguro ? techoSeguro : objetivo;
  }

  const IndicadorGestoOSD({
    super.key,
    required this.tipoGesto,
    this.valor = 0.0,
    this.diferenciaSegundos = 0,
    this.posicionObjetivoMs = 0,
    this.duracionTotalMs = 0,
    this.esSaltoRapido = false,
    this.porcentajeZoom = 1.0,
    this.etiquetaZoomEspecial = '',
    this.tituloCapitulo = '',
    this.indiceCapitulo = 0,
    this.totalCapitulos = 0,
  });

  @override
  State<IndicadorGestoOSD> createState() => _IndicadorGestoOSDState();
}

class _IndicadorGestoOSDState extends State<IndicadorGestoOSD>
    with TickerProviderStateMixin {
  static const Duration _duracionEntrada = Duration(milliseconds: 220);
  static const Duration _duracionSalida = Duration(milliseconds: 240);

  late final AnimationController _controladorBrillo;
  late final AnimationController _controladorVolumen;

  late final Animation<double> _opacidadBrillo;
  late final Animation<Offset> _desplazamientoBrillo;
  late final Animation<double> _escalaBrillo;

  late final Animation<double> _opacidadVolumen;
  late final Animation<Offset> _desplazamientoVolumen;
  late final Animation<double> _escalaVolumen;

  // Conservan el último valor real de cada barra para que durante la animación
  // de salida no salte al valor del otro control.
  double _ultimoValorBrillo = 0.5;
  double _ultimoValorVolumen = 0.5;
  bool _animacionesInicializadas = false;

  @override
  void initState() {
    super.initState();
    _controladorBrillo = AnimationController(
      vsync: this,
      duration: _duracionEntrada,
      reverseDuration: _duracionSalida,
    )..addStatusListener(_alCambiarEstadoAnimacion);

    _controladorVolumen = AnimationController(
      vsync: this,
      duration: _duracionEntrada,
      reverseDuration: _duracionSalida,
    )..addStatusListener(_alCambiarEstadoAnimacion);

    final curvaBrillo = CurvedAnimation(
      parent: _controladorBrillo,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInOutCubic,
    );
    _opacidadBrillo = CurvedAnimation(
      parent: _controladorBrillo,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeOut,
    );
    _desplazamientoBrillo = Tween<Offset>(
      begin: const Offset(0.42, 0.0),
      end: Offset.zero,
    ).animate(curvaBrillo);
    _escalaBrillo = Tween<double>(begin: 0.92, end: 1.0).animate(curvaBrillo);

    final curvaVolumen = CurvedAnimation(
      parent: _controladorVolumen,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInOutCubic,
    );
    _opacidadVolumen = CurvedAnimation(
      parent: _controladorVolumen,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeOut,
    );
    _desplazamientoVolumen = Tween<Offset>(
      begin: const Offset(-0.42, 0.0),
      end: Offset.zero,
    ).animate(curvaVolumen);
    _escalaVolumen = Tween<double>(begin: 0.92, end: 1.0).animate(curvaVolumen);

    _actualizarValoresEnCache();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_animacionesInicializadas) {
      _animacionesInicializadas = true;
      _sincronizarAnimaciones(
        reducirMovimiento: MediaQuery.disableAnimationsOf(context),
      );
    }
  }

  @override
  void didUpdateWidget(covariant IndicadorGestoOSD oldWidget) {
    super.didUpdateWidget(oldWidget);
    _actualizarValoresEnCache();
    _sincronizarAnimaciones(
      reducirMovimiento: MediaQuery.disableAnimationsOf(context),
    );
  }

  @override
  void dispose() {
    _controladorBrillo.removeStatusListener(_alCambiarEstadoAnimacion);
    _controladorVolumen.removeStatusListener(_alCambiarEstadoAnimacion);
    _controladorBrillo.dispose();
    _controladorVolumen.dispose();
    super.dispose();
  }

  void _alCambiarEstadoAnimacion(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && mounted) {
      setState(() {});
    }
  }

  void _actualizarValoresEnCache() {
    if (widget.tipoGesto == TipoGestoOSD.brillo) {
      _ultimoValorBrillo = widget.valor;
    } else if (widget.tipoGesto == TipoGestoOSD.volumen) {
      _ultimoValorVolumen = widget.valor;
    }
  }

  void _sincronizarAnimaciones({required bool reducirMovimiento}) {
    final mostrarBrillo = widget.tipoGesto == TipoGestoOSD.brillo;
    final mostrarVolumen = widget.tipoGesto == TipoGestoOSD.volumen;

    _actualizarControlador(
      _controladorBrillo,
      mostrar: mostrarBrillo,
      reducirMovimiento: reducirMovimiento,
    );
    _actualizarControlador(
      _controladorVolumen,
      mostrar: mostrarVolumen,
      reducirMovimiento: reducirMovimiento,
    );
  }

  void _actualizarControlador(
    AnimationController controlador, {
    required bool mostrar,
    required bool reducirMovimiento,
  }) {
    if (reducirMovimiento) {
      controlador.value = mostrar ? 1.0 : 0.0;
      return;
    }

    if (mostrar) {
      if (controlador.status != AnimationStatus.forward &&
          controlador.status != AnimationStatus.completed) {
        unawaited(controlador.forward());
      }
    } else {
      if (controlador.status != AnimationStatus.reverse &&
          controlador.status != AnimationStatus.dismissed) {
        unawaited(controlador.reverse());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final brilloActivo =
        widget.tipoGesto == TipoGestoOSD.brillo ||
        !_controladorBrillo.isDismissed;
    final volumenActivo =
        widget.tipoGesto == TipoGestoOSD.volumen ||
        !_controladorVolumen.isDismissed;
    final otroGestoActivo =
        widget.tipoGesto != TipoGestoOSD.ninguno &&
        widget.tipoGesto != TipoGestoOSD.brillo &&
        widget.tipoGesto != TipoGestoOSD.volumen;

    if (!brilloActivo && !volumenActivo && !otroGestoActivo) {
      return const SizedBox.shrink();
    }

    final tamanoPantalla = MediaQuery.sizeOf(context);
    final insets = MediaQuery.paddingOf(context);
    final orientacion = MediaQuery.orientationOf(context);
    final esLandscape = orientacion == Orientation.landscape;
    final separacionDerecha = (esLandscape ? 48.0 : 32.0) + insets.right;
    final separacionIzquierda = (esLandscape ? 48.0 : 32.0) + insets.left;
    final alturaCapsula = IndicadorGestoOSD.calcularAlturaCapsulaLateral(
      tamanoPantalla: tamanoPantalla,
      paddingSeguro: insets,
      orientacion: orientacion,
    );
    final esModoNocheActivo = _ultimoValorBrillo < 0.0;
    final esBoostVolumenActivo = _ultimoValorVolumen > 1.005;

    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (brilloActivo)
            _CapsulaLateralAnimada(
              alineacion: Alignment.centerRight,
              paddingLateral: EdgeInsets.only(right: separacionDerecha),
              altura: alturaCapsula,
              colorBorde: esModoNocheActivo
                  ? const Color(0xFF9FA8DA).withValues(alpha: 0.38)
                  : null,
              opacidad: _opacidadBrillo,
              desplazamiento: _desplazamientoBrillo,
              escala: _escalaBrillo,
              child: _ContenidoBrilloOSD(valor: _ultimoValorBrillo),
            ),
          if (volumenActivo)
            _CapsulaLateralAnimada(
              alineacion: Alignment.centerLeft,
              paddingLateral: EdgeInsets.only(left: separacionIzquierda),
              altura: alturaCapsula,
              colorBorde: esBoostVolumenActivo
                  ? ColoresApp.acentoBoost.withValues(alpha: 0.48)
                  : null,
              opacidad: _opacidadVolumen,
              desplazamiento: _desplazamientoVolumen,
              escala: _escalaVolumen,
              child: _ContenidoVolumenOSD(valor: _ultimoValorVolumen),
            ),
          if (otroGestoActivo) _construirOtroOSD(context),
        ],
      ),
    );
  }

  Widget _construirOtroOSD(BuildContext context) {
    switch (widget.tipoGesto) {
      case TipoGestoOSD.posicionTiempo:
        if (widget.esSaltoRapido) {
          return _PastillaSaltoRapidoMinimalista(
            diferenciaSegundos: widget.diferenciaSegundos,
          );
        }
        return _PastillaArrastreTiempoMinimalista(
          diferenciaSegundos: widget.diferenciaSegundos,
          posicionObjetivoMs: widget.posicionObjetivoMs,
          duracionTotalMs: widget.duracionTotalMs,
        );

      case TipoGestoOSD.zoom:
        return _construirPastillaZoom(context);

      case TipoGestoOSD.capitulo:
        return _construirPastillaCapitulo(context);

      case TipoGestoOSD.ninguno:
      case TipoGestoOSD.brillo:
      case TipoGestoOSD.volumen:
        return const SizedBox.shrink();
    }
  }

  /// Pastilla OSD flotante superior para cambio de capítulo.
  Widget _construirPastillaCapitulo(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    final prefijo = widget.totalCapitulos > 0
        ? 'Cap. ${widget.indiceCapitulo}/${widget.totalCapitulos} · '
        : '';
    final tiempo = ModeloVideo.formatearTiempo(widget.posicionObjetivoMs);

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.only(top: insets.top + 28, left: 24, right: 24),
        child: SuperficieGlass(
          borderRadius: BorderRadius.circular(24),
          esBotonReproductor: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          colorTinte: const Color(0xFF10131C),
          multiplicadorTinte: 1.15,
          colorRespaldo: ColoresApp.fondoOSD,
          bordeRespaldo: Border.all(
            color: ColoresApp.bordeOSD,
            width: 1.0,
          ),
          sombras: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 14,
              spreadRadius: 1,
            ),
          ],
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.bookmarks_rounded,
                color: ColoresApp.acentoPrimario,
                size: 18,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '$prefijo${widget.tituloCapitulo} ($tiempo)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Pastilla OSD flotante superior para el zoom multitáctil y acoples suaves.
  Widget _construirPastillaZoom(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    final porcentajeEntero = (widget.porcentajeZoom * 100).round();
    final esOriginal = porcentajeEntero == 100 &&
        widget.etiquetaZoomEspecial.isEmpty;
    final esMenorAOriginal = porcentajeEntero < 100;
    final tieneEtiquetaEspecial = widget.etiquetaZoomEspecial.isNotEmpty;

    final IconData icono = esOriginal
        ? Icons.zoom_out_map_rounded
        : tieneEtiquetaEspecial
            ? Icons.fit_screen_rounded
            : esMenorAOriginal
                ? Icons.zoom_out_rounded
                : Icons.zoom_in_rounded;

    final String texto = esOriginal
        ? 'Ajuste Original (100%)'
        : tieneEtiquetaEspecial
            ? '${widget.etiquetaZoomEspecial} ($porcentajeEntero%)'
            : '$porcentajeEntero%';

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.only(top: insets.top + 28),
        child: SuperficieGlass(
          borderRadius: BorderRadius.circular(24),
          esBotonReproductor: true,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          colorTinte: const Color(0xFF10131C),
          multiplicadorTinte: 1.15,
          colorRespaldo: ColoresApp.fondoOSD,
          bordeRespaldo: Border.all(
            color: ColoresApp.bordeOSD,
            width: 1.0,
          ),
          sombras: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 14,
              spreadRadius: 1,
            ),
          ],
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icono,
                color: esOriginal ? Colors.white70 : ColoresApp.acentoPrimario,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                texto,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.3,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatearDeltaSaltoOSD(int diferenciaSegundos) {
  final esAdelantar = diferenciaSegundos >= 0;
  final signo = esAdelantar ? '+' : '-';
  final segAbs = diferenciaSegundos.abs();
  final minutos = segAbs ~/ 60;
  final segundos = segAbs % 60;
  if (minutos > 0) {
    return '$signo${minutos}m ${segundos.toString().padLeft(2, '0')}s';
  }
  return '$signo${segundos}s';
}

/// Pastilla ultra-minimalista lateral para saltos rápidos (+10s, +20s, +30s / -10s...).
/// Se ubica en el tercio derecho (adelantar) o izquierdo (retroceder) dejando el
/// centro del video completamente libre, con micro-pulso ligero por GPU en cada toque.
class _PastillaSaltoRapidoMinimalista extends StatefulWidget {
  final int diferenciaSegundos;

  const _PastillaSaltoRapidoMinimalista({required this.diferenciaSegundos});

  @override
  State<_PastillaSaltoRapidoMinimalista> createState() =>
      _PastillaSaltoRapidoMinimalistaState();
}

class _PastillaSaltoRapidoMinimalistaState
    extends State<_PastillaSaltoRapidoMinimalista>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulso;
  late final Animation<double> _escala;

  @override
  void initState() {
    super.initState();
    _pulso = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
    _escala = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.94, end: 1.06),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.06, end: 1.0),
        weight: 55,
      ),
    ]).animate(CurvedAnimation(parent: _pulso, curve: Curves.easeOutCubic));
    unawaited(_pulso.forward());
  }

  @override
  void didUpdateWidget(covariant _PastillaSaltoRapidoMinimalista oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.diferenciaSegundos != widget.diferenciaSegundos) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _pulso.value = 1.0;
      } else {
        unawaited(_pulso.forward(from: 0.0));
      }
    }
  }

  @override
  void dispose() {
    _pulso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final esAdelantar = widget.diferenciaSegundos >= 0;
    final textoDelta = _formatearDeltaSaltoOSD(widget.diferenciaSegundos);
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);
    final acento = ColoresApp.acentoPrimario;

    final pastilla = SuperficieGlass(
      borderRadius: BorderRadius.circular(22),
      esBotonReproductor: true,
      multiplicadorTinte: 0.95,
      grosorBorde: 0.9,
      colorRespaldo: const Color(0x960A0D14),
      bordeRespaldo: Border.all(
        color: Colors.white.withValues(alpha: 0.14),
        width: 0.9,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!esAdelantar) ...[
            Icon(Icons.fast_rewind_rounded, color: acento, size: 18),
            const SizedBox(width: 5),
          ],
          Text(
            textoDelta,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          if (esAdelantar) ...[
            const SizedBox(width: 5),
            Icon(Icons.fast_forward_rounded, color: acento, size: 18),
          ],
        ],
      ),
    );

    return Align(
      alignment: esAdelantar
          ? const Alignment(0.58, 0.0)
          : const Alignment(-0.58, 0.0),
      child: sinAnimacion
          ? pastilla
          : ScaleTransition(scale: _escala, child: pastilla),
    );
  }
}

/// Pastilla compacta superior para arrastre horizontal (scrubbing con dedo)
/// que deja el centro de la imagen despejado.
class _PastillaArrastreTiempoMinimalista extends StatelessWidget {
  final int diferenciaSegundos;
  final int posicionObjetivoMs;
  final int duracionTotalMs;

  const _PastillaArrastreTiempoMinimalista({
    required this.diferenciaSegundos,
    required this.posicionObjetivoMs,
    required this.duracionTotalMs,
  });

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    final esAdelantar = diferenciaSegundos >= 0;
    final textoDelta = _formatearDeltaSaltoOSD(diferenciaSegundos);
    final tiempoActual = ModeloVideo.formatearTiempo(posicionObjetivoMs);
    final tiempoTotal = ModeloVideo.formatearTiempo(duracionTotalMs);

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.only(top: insets.top + 24, left: 20, right: 20),
        child: SuperficieGlass(
          borderRadius: BorderRadius.circular(20),
          esBotonReproductor: true,
          multiplicadorTinte: 1.05,
          grosorBorde: 0.9,
          colorRespaldo: const Color(0xB80A0D14),
          bordeRespaldo: Border.all(
            color: Colors.white.withValues(alpha: 0.14),
            width: 0.9,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                esAdelantar
                    ? Icons.fast_forward_rounded
                    : Icons.fast_rewind_rounded,
                color: ColoresApp.acentoPrimario,
                size: 17,
              ),
              const SizedBox(width: 6),
              Text(
                textoDelta,
                style: TextStyle(
                  color: ColoresApp.acentoPrimario,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Text(
                ' · ',
                style: TextStyle(color: Colors.white54, fontSize: 12.5),
              ),
              Text(
                '$tiempoActual / $tiempoTotal',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cápsula lateral vertical animada con entrada/salida fluida por GPU
/// (deslizamiento + escala sutil + opacidad) sin reconstruir el contenido
/// en cada fotograma de la transición.
class _CapsulaLateralAnimada extends StatelessWidget {
  final Alignment alineacion;
  final EdgeInsets paddingLateral;
  final double altura;
  final Color? colorBorde;
  final Animation<double> opacidad;
  final Animation<Offset> desplazamiento;
  final Animation<double> escala;
  final Widget child;

  const _CapsulaLateralAnimada({
    required this.alineacion,
    required this.paddingLateral,
    required this.altura,
    this.colorBorde,
    required this.opacidad,
    required this.desplazamiento,
    required this.escala,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alineacion,
      child: Padding(
        padding: paddingLateral,
        child: FadeTransition(
          opacity: opacidad,
          child: SlideTransition(
            position: desplazamiento,
            child: ScaleTransition(
              scale: escala,
              child: SuperficieGlass(
                width: IndicadorGestoOSD.anchoCapsulaLateral,
                height: altura,
                borderRadius: BorderRadius.circular(22),
                esBotonReproductor: true,
                multiplicadorTinte: 0.85,
                colorBorde: colorBorde,
                grosorBorde: colorBorde != null ? 1.2 : 1.0,
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 4,
                ),
                colorRespaldo: Colors.black.withValues(alpha: 0.38),
                bordeRespaldo: Border.all(
                  color: colorBorde ?? Colors.white.withValues(alpha: 0.15),
                  width: colorBorde != null ? 1.2 : 1.0,
                ),
                sombras: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ],
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Contenido de Brillo / Modo Noche en cápsula vertical derecha.
class _ContenidoBrilloOSD extends StatelessWidget {
  final double valor;

  const _ContenidoBrilloOSD({required this.valor});

  @override
  Widget build(BuildContext context) {
    final esModoNoche = valor < 0.0;
    final int porcentaje;
    final double progreso;
    final Color colorAcento;
    final IconData icono;

    if (esModoNoche) {
      porcentaje = ((-valor) * 100).round().clamp(1, 100);
      progreso = (-valor).clamp(0.0, 1.0);
      colorAcento = const Color(0xFF9FA8DA); // Lavanda suave nocturno
      icono = Icons.bedtime_rounded;
    } else {
      porcentaje = (valor * 100).round();
      progreso = valor.clamp(0.0, 1.0);
      colorAcento = ColoresApp.acentoAzul;
      icono = porcentaje > 50
          ? Icons.brightness_high_rounded
          : Icons.brightness_medium_rounded;
    }

    return Column(
      mainAxisSize: MainAxisSize.max,
      children: [
        Icon(icono, color: colorAcento, size: 20),
        const SizedBox(height: 8),
        Expanded(
          child: Container(
            width: 5,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(3),
            ),
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: progreso,
              child: Container(
                decoration: BoxDecoration(
                  color: colorAcento,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '$porcentaje%',
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            color: colorAcento,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Contenido de Volumen (0%–100%) y Amplificador Boost (101%–200%) en cápsula vertical izquierda.
class _ContenidoVolumenOSD extends StatelessWidget {
  final double valor;

  const _ContenidoVolumenOSD({required this.valor});

  @override
  Widget build(BuildContext context) {
    final esBoost = valor > 1.005;
    final porcentaje = (valor * 100).round().clamp(0, 200);
    final progresoNormal = valor.clamp(0.0, 1.0);
    final progresoBoost = (valor - 1.0).clamp(0.0, 1.0);

    final IconData iconoVol;
    final Color colorIcono;
    if (esBoost) {
      iconoVol = Icons.graphic_eq_rounded;
      colorIcono = ColoresApp.acentoBoost;
    } else if (porcentaje == 0) {
      iconoVol = Icons.volume_off_rounded;
      colorIcono = ColoresApp.acentoPrimario;
    } else if (porcentaje < 40) {
      iconoVol = Icons.volume_down_rounded;
      colorIcono = ColoresApp.acentoPrimario;
    } else {
      iconoVol = Icons.volume_up_rounded;
      colorIcono = ColoresApp.acentoPrimario;
    }

    return Column(
      mainAxisSize: MainAxisSize.max,
      children: [
        Icon(iconoVol, color: colorIcono, size: 20),
        const SizedBox(height: 8),
        Expanded(
          child: Container(
            width: 5,
            decoration: BoxDecoration(
              color: esBoost
                  ? ColoresApp.acentoPrimario.withValues(alpha: 0.55)
                  : Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(3),
            ),
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: esBoost ? progresoBoost : progresoNormal,
              child: Container(
                decoration: BoxDecoration(
                  color: esBoost ? null : ColoresApp.acentoPrimario,
                  gradient: esBoost
                      ? const LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            ColoresApp.acentoBoost,
                            Color(0xFFFFD166),
                          ],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        if (esBoost)
          const Padding(
            padding: EdgeInsets.only(bottom: 1),
            child: Text(
              'BOOST',
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: ColoresApp.acentoBoost,
                fontSize: 7.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
            ),
          ),
        Text(
          '$porcentaje%',
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            color: esBoost
                ? ColoresApp.acentoBoost
                : ColoresApp.textoPrincipal,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
