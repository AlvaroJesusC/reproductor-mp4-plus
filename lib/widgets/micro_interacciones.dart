import 'package:flutter/material.dart';

/// Devuelve [Duration.zero] si el sistema tiene activada la reducción de movimiento.
Duration duracionAnimacionSegura(BuildContext context, Duration base) {
  return MediaQuery.disableAnimationsOf(context) ? Duration.zero : base;
}

/// Envoltorio ultraligero de respuesta táctil inmediata (mismo frame) en GPU.
///
/// Usa [Listener] para observar `pointerDown/Up/Cancel` sin interferir jamás con
/// la arena de gestos de [InkWell], scroll o menús contextuales internos.
class EfectoPresionSuave extends StatefulWidget {
  final Widget child;
  final double escalaPresionado;
  final Duration duracion;

  const EfectoPresionSuave({
    super.key,
    required this.child,
    this.escalaPresionado = 0.975,
    this.duracion = const Duration(milliseconds: 110),
  });

  @override
  State<EfectoPresionSuave> createState() => _EfectoPresionSuaveState();
}

class _EfectoPresionSuaveState extends State<EfectoPresionSuave> {
  bool _presionado = false;

  void _actualizarEstado(bool nuevo) {
    if (_presionado == nuevo || !mounted) return;
    setState(() {
      _presionado = nuevo;
    });
  }

  @override
  Widget build(BuildContext context) {
    final reducir = MediaQuery.disableAnimationsOf(context);
    if (reducir) return widget.child;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _actualizarEstado(true),
      onPointerUp: (_) => _actualizarEstado(false),
      onPointerCancel: (_) => _actualizarEstado(false),
      child: AnimatedScale(
        scale: _presionado ? widget.escalaPresionado : 1.0,
        duration: widget.duracion,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Entrada sutil de una sola ejecución (`Fade` + micro-desplazamiento vertical)
/// en GPU, sin bloquear toques y con fallback instantáneo bajo movimiento reducido.
class EntradaSuave extends StatefulWidget {
  final Widget child;
  final Duration duracion;
  final double desplazamientoY;

  const EntradaSuave({
    super.key,
    required this.child,
    this.duracion = const Duration(milliseconds: 240),
    this.desplazamientoY = 10.0,
  });

  @override
  State<EntradaSuave> createState() => _EntradaSuaveState();
}

class _EntradaSuaveState extends State<EntradaSuave>
    with SingleTickerProviderStateMixin {
  AnimationController? _controlador;
  Animation<double>? _opacidad;
  Animation<Offset>? _desplazamiento;
  bool _animacionIniciada = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animacionIniciada) return;
    _animacionIniciada = true;

    if (MediaQuery.disableAnimationsOf(context)) return;

    final ctrl = AnimationController(vsync: this, duration: widget.duracion);
    final curva = CurvedAnimation(parent: ctrl, curve: Curves.easeOutCubic);
    _controlador = ctrl;
    _opacidad = curva;
    _desplazamiento = Tween<Offset>(
      begin: Offset(0, widget.desplazamientoY / 100),
      end: Offset.zero,
    ).animate(curva);
    ctrl.forward();
  }

  @override
  void dispose() {
    _controlador?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final opacidad = _opacidad;
    final desplazamiento = _desplazamiento;
    if (opacidad == null || desplazamiento == null) {
      return widget.child;
    }

    return FadeTransition(
      opacity: opacidad,
      child: SlideTransition(position: desplazamiento, child: widget.child),
    );
  }
}
