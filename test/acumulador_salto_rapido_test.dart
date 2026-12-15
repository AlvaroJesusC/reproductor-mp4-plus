import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/servicios/acumulador_salto_rapido.dart';

void main() {
  group('AcumuladorSaltoRapido', () {
    test('acumula saltos consecutivos dentro de la ventana sin depender de posición obsoleta del motor', () {
      final acumulador = AcumuladorSaltoRapido(
        ventanaAcumulacion: const Duration(milliseconds: 800),
      );
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);

      final r1 = acumulador.registrarSalto(
        deltaSegundos: 10,
        posicionActualMotorMs: 30000,
        duracionTotalMs: 300000,
        ahora: t0,
      );
      expect(r1.destinoMs, 40000);
      expect(r1.deltaAcumuladoSegundos, 10);

      // Segundo toque 200ms después: el motor todavía reporta 30000ms
      final r2 = acumulador.registrarSalto(
        deltaSegundos: 10,
        posicionActualMotorMs: 30000,
        duracionTotalMs: 300000,
        ahora: t0.add(const Duration(milliseconds: 200)),
      );
      expect(r2.destinoMs, 50000);
      expect(r2.deltaAcumuladoSegundos, 20);

      // Tercer toque 400ms después
      final r3 = acumulador.registrarSalto(
        deltaSegundos: 10,
        posicionActualMotorMs: 35000,
        duracionTotalMs: 300000,
        ahora: t0.add(const Duration(milliseconds: 400)),
      );
      expect(r3.destinoMs, 60000);
      expect(r3.deltaAcumuladoSegundos, 30);
    });

    test('reinicia la ráfaga tras vencer la ventana temporal', () {
      final acumulador = AcumuladorSaltoRapido(
        ventanaAcumulacion: const Duration(milliseconds: 500),
      );
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);

      acumulador.registrarSalto(
        deltaSegundos: 10,
        posicionActualMotorMs: 10000,
        duracionTotalMs: 200000,
        ahora: t0,
      );

      final trasExpirar = acumulador.registrarSalto(
        deltaSegundos: 10,
        posicionActualMotorMs: 22000,
        duracionTotalMs: 200000,
        ahora: t0.add(const Duration(milliseconds: 900)),
      );
      expect(trasExpirar.destinoMs, 32000);
      expect(trasExpirar.deltaAcumuladoSegundos, 10);
    });

    test('respeta límites [0, duracionTotalMs] y maneja cambio de dirección', () {
      final acumulador = AcumuladorSaltoRapido();
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);

      // Tope superior
      final alFinal = acumulador.registrarSalto(
        deltaSegundos: 10,
        posicionActualMotorMs: 55000,
        duracionTotalMs: 60000,
        ahora: t0,
      );
      expect(alFinal.destinoMs, 60000);
      expect(alFinal.deltaAcumuladoSegundos, 10);

      // Cambio de dirección inmediato parte del último destino (60s -> 50s)
      final reversa = acumulador.registrarSalto(
        deltaSegundos: -10,
        posicionActualMotorMs: 55000,
        duracionTotalMs: 60000,
        ahora: t0.add(const Duration(milliseconds: 150)),
      );
      expect(reversa.destinoMs, 50000);
      expect(reversa.deltaAcumuladoSegundos, -10);

      // Tope inferior en 0
      acumulador.reiniciar();
      final alInicio = acumulador.registrarSalto(
        deltaSegundos: -10,
        posicionActualMotorMs: 4000,
        duracionTotalMs: 60000,
        ahora: t0.add(const Duration(seconds: 2)),
      );
      expect(alInicio.destinoMs, 0);
      expect(alInicio.deltaAcumuladoSegundos, -10);
    });

    test('ignora ticks obsoletos del motor durante debounce y tras eco optimista del wrapper', () {
      final acumulador = AcumuladorSaltoRapido(
        ventanaAcumulacion: const Duration(milliseconds: 950),
        ventanaConfirmacionMotor: const Duration(milliseconds: 900),
        duracionMinimaConfirmacion: const Duration(milliseconds: 120),
        toleranciaConfirmacionMs: 2000,
      );
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);

      // Usuario toca +10s dos veces en ráfaga (30s -> 50s)
      acumulador.registrarSalto(
        deltaSegundos: 10,
        posicionActualMotorMs: 30000,
        duracionTotalMs: 300000,
        ahora: t0,
      );
      final r2 = acumulador.registrarSalto(
        deltaSegundos: 10,
        posicionActualMotorMs: 30000,
        duracionTotalMs: 300000,
        ahora: t0.add(const Duration(milliseconds: 100)),
      );
      expect(r2.destinoMs, 50000);
      expect(acumulador.tieneSeekPendienteDespacho, isTrue);
      expect(acumulador.obtenerPosicionOptimistaActiva(ahora: t0), 50000);

      // Mientras espera debounce, cualquier tick del motor debe ignorarse
      expect(
        acumulador.debeIgnorarPosicionMotor(
          30200,
          ahora: t0.add(const Duration(milliseconds: 150)),
        ),
        isTrue,
      );

      // Se despacha el único seek exacto coalescido a 50s
      final tDespacho = t0.add(const Duration(milliseconds: 280));
      acumulador.marcarSeekDespachado(50000, ahora: tDespacho);
      expect(acumulador.tieneSeekPendienteDespacho, isFalse);

      // 1ms después: media_kit emite eco optimista (50000) -> se acepta pero
      // la guarda sigue armada para absorber un tick viejo inmediato de libmpv
      expect(
        acumulador.debeIgnorarPosicionMotor(
          50000,
          ahora: tDespacho.add(const Duration(milliseconds: 1)),
        ),
        isFalse,
      );
      expect(
        acumulador.debeIgnorarPosicionMotor(
          30350,
          ahora: tDespacho.add(const Duration(milliseconds: 25)),
        ),
        isTrue,
      );

      // 160ms después: libmpv aterriza en 50120ms -> se confirma y libera la guarda
      expect(
        acumulador.debeIgnorarPosicionMotor(
          50120,
          ahora: tDespacho.add(const Duration(milliseconds: 160)),
        ),
        isFalse,
      );
      expect(
        acumulador.obtenerPosicionOptimistaActiva(
          ahora: tDespacho.add(const Duration(milliseconds: 170)),
        ),
        isNull,
      );
    });

    test('no repite el mismo frame si vence la ventana del OSD mientras el motor aún no aterriza', () {
      final acumulador = AcumuladorSaltoRapido(
        ventanaAcumulacion: const Duration(milliseconds: 500),
        ventanaConfirmacionMotor: const Duration(milliseconds: 900),
      );
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);

      // Primer salto: 10s -> 20s, despachado a t=180ms
      acumulador.registrarSalto(
        deltaSegundos: 10,
        posicionActualMotorMs: 10000,
        duracionTotalMs: 200000,
        ahora: t0,
      );
      acumulador.marcarSeekDespachado(
        20000,
        ahora: t0.add(const Duration(milliseconds: 180)),
      );

      // A t=650ms la ventana del OSD (500ms) ya venció, pero el motor todavía
      // reporta 10200ms dentro de la ventana de confirmación (900ms desde 180ms).
      // El nuevo salto debe partir desde 20000ms -> 30000ms (nunca repetir 20000ms).
      final siguiente = acumulador.registrarSalto(
        deltaSegundos: 10,
        posicionActualMotorMs: 10200,
        duracionTotalMs: 200000,
        ahora: t0.add(const Duration(milliseconds: 650)),
      );
      expect(siguiente.destinoMs, 30000);
      expect(siguiente.deltaAcumuladoSegundos, 10);
    });

    test('libera automáticamente la guarda al vencer la ventana de confirmación', () {
      final acumulador = AcumuladorSaltoRapido(
        ventanaConfirmacionMotor: const Duration(milliseconds: 600),
      );
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);

      acumulador.marcarSeekDespachado(40000, ahora: t0);
      expect(
        acumulador.debeIgnorarPosicionMotor(
          10000,
          ahora: t0.add(const Duration(milliseconds: 300)),
        ),
        isTrue,
      );
      expect(
        acumulador.debeIgnorarPosicionMotor(
          10000,
          ahora: t0.add(const Duration(milliseconds: 650)),
        ),
        isFalse,
      );
      expect(
        acumulador.obtenerPosicionOptimistaActiva(
          ahora: t0.add(const Duration(milliseconds: 650)),
        ),
        isNull,
      );
    });
  });
}
