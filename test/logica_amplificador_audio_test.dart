import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/servicios/logica_amplificador_audio.dart';

void main() {
  group('LogicaAmplificadorAudio', () {
    test('normalizarBoost acota valores inválidos y residuos flotantes', () {
      expect(LogicaAmplificadorAudio.normalizarBoost(double.nan), 1.0);
      expect(LogicaAmplificadorAudio.normalizarBoost(double.infinity), 1.0);
      expect(LogicaAmplificadorAudio.normalizarBoost(0.5), 1.0);
      expect(LogicaAmplificadorAudio.normalizarBoost(1.002), 1.0);
      expect(LogicaAmplificadorAudio.normalizarBoost(1.5), 1.5);
      expect(LogicaAmplificadorAudio.normalizarBoost(3.2), 2.0);
    });

    test('calcula ganancia en dB y conversión a volumen libmpv', () {
      expect(LogicaAmplificadorAudio.aVolumenMpv(1.0), 100.0);
      expect(LogicaAmplificadorAudio.aVolumenMpv(1.5), 150.0);
      expect(LogicaAmplificadorAudio.aVolumenMpv(2.0), 200.0);
      expect(LogicaAmplificadorAudio.desdeVolumenMpv(85.0), 1.0);
      expect(LogicaAmplificadorAudio.desdeVolumenMpv(165.0), closeTo(1.65, 0.001));

      expect(LogicaAmplificadorAudio.calcularGananciaDb(1.0), 0.0);
      expect(LogicaAmplificadorAudio.formatearDb(1.0), '0.0 dB');
      expect(LogicaAmplificadorAudio.calcularGananciaDb(1.5), closeTo(10.57, 0.05));
      expect(LogicaAmplificadorAudio.formatearDb(1.5), '+10.6 dB');
      expect(LogicaAmplificadorAudio.calcularGananciaDb(2.0), closeTo(18.06, 0.05));
    });

    test('subir gesto cruza 100% hacia Boost cuando está habilitado', () {
      final res = LogicaAmplificadorAudio.aplicarDeltaGestoVolumen(
        volumenSistema: 0.85,
        boostActual: 1.0,
        delta: 0.35,
        boostHabilitado: true,
      );

      expect(res.volumenSistema, 1.0);
      expect(res.boostAudio, closeTo(1.20, 0.001));
      expect(res.valorOsd, closeTo(1.20, 0.001));
      expect(res.entroEnBoost, isTrue);
      expect(res.alcanzoLimite, isFalse);
    });

    test('subir gesto no supera 100% cuando Boost en gesto está desactivado', () {
      final res = LogicaAmplificadorAudio.aplicarDeltaGestoVolumen(
        volumenSistema: 0.90,
        boostActual: 1.0,
        delta: 0.30,
        boostHabilitado: false,
      );

      expect(res.volumenSistema, 1.0);
      expect(res.boostAudio, 1.0);
      expect(res.valorOsd, 1.0);
      expect(res.entroEnBoost, isFalse);
      expect(res.alcanzoLimite, isTrue);
    });

    test('bajar gesto reduce primero el Boost y luego el volumen del sistema', () {
      final res = LogicaAmplificadorAudio.aplicarDeltaGestoVolumen(
        volumenSistema: 1.0,
        boostActual: 1.30,
        delta: -0.50,
        boostHabilitado: true,
      );

      expect(res.boostAudio, 1.0);
      expect(res.volumenSistema, closeTo(0.80, 0.001));
      expect(res.valorOsd, closeTo(0.80, 0.001));
      expect(res.entroEnBoost, isFalse);
    });

    test('con Boost manual y hardware <100%, el gesto ajusta Boost sin saltos', () {
      final bajando = LogicaAmplificadorAudio.aplicarDeltaGestoVolumen(
        volumenSistema: 0.70,
        boostActual: 1.50,
        delta: -0.20,
        boostHabilitado: true,
      );
      expect(bajando.volumenSistema, 0.70);
      expect(bajando.boostAudio, closeTo(1.30, 0.001));
      expect(bajando.valorOsd, closeTo(1.30, 0.001));

      final subiendo = LogicaAmplificadorAudio.aplicarDeltaGestoVolumen(
        volumenSistema: 0.70,
        boostActual: 1.50,
        delta: 0.25,
        boostHabilitado: true,
      );
      expect(subiendo.volumenSistema, 0.70);
      expect(subiendo.boostAudio, closeTo(1.75, 0.001));
      expect(subiendo.valorOsd, closeTo(1.75, 0.001));
    });

    test('alcanza límite superior en 200% y avisa una sola vez', () {
      final techo = LogicaAmplificadorAudio.aplicarDeltaGestoVolumen(
        volumenSistema: 1.0,
        boostActual: 1.90,
        delta: 0.30,
        boostHabilitado: true,
      );
      expect(techo.boostAudio, 2.0);
      expect(techo.alcanzoLimite, isTrue);

      final yaEnTecho = LogicaAmplificadorAudio.aplicarDeltaGestoVolumen(
        volumenSistema: 1.0,
        boostActual: 2.0,
        delta: 0.15,
        boostHabilitado: true,
      );
      expect(yaEnTecho.boostAudio, 2.0);
      expect(yaEnTecho.alcanzoLimite, isFalse);
    });
  });
}
