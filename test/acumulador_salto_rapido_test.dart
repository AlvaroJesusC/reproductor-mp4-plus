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
  });
}
