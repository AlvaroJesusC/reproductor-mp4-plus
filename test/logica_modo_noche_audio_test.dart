import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/servicios/logica_modo_noche_audio.dart';

void main() {
  group('LogicaModoNocheAudio', () {
    test('construye cadena af persistente etiquetada en neutro (g=0) sin reconstrucción', () {
      final cadena = LogicaModoNocheAudio.construirCadenaAf(intensidad: 0.0);
      expect(
        cadena,
        '@noche_bajos:lavfi=[equalizer=f=80:width_type=o:w=1.5:g=0],'
        '@noche_voces:lavfi=[equalizer=f=2000:width_type=o:w=1.8:g=0],'
        '@noche_agudos:lavfi=[equalizer=f=10000:width_type=o:w=1.5:g=0]',
      );
    });

    test('calcula ganancias completas al 100% y comandos af-command válidos', () {
      final comandos = LogicaModoNocheAudio.construirComandosGanancia(1.0);
      expect(comandos, [
        ['af-command', 'noche_bajos', 'g', '-7.00'],
        ['af-command', 'noche_voces', 'g', '5.00'],
        ['af-command', 'noche_agudos', 'g', '-3.00'],
      ]);

      final comandosNeutro = LogicaModoNocheAudio.construirComandosGanancia(0.0);
      expect(comandosNeutro, [
        ['af-command', 'noche_bajos', 'g', '0'],
        ['af-command', 'noche_voces', 'g', '0'],
        ['af-command', 'noche_agudos', 'g', '0'],
      ]);
    });

    test('genera una rampa monótona suave al activar, desactivar e invertir a mitad de camino', () {
      final subida = LogicaModoNocheAudio.generarPasosRampa(
        inicio: 0.0,
        fin: 1.0,
      );
      expect(subida.length, LogicaModoNocheAudio.pasosRampa);
      expect(subida.last, 1.0);
      for (var i = 1; i < subida.length; i++) {
        expect(subida[i], greaterThan(subida[i - 1]));
      }

      final bajadaParcial = LogicaModoNocheAudio.generarPasosRampa(
        inicio: 0.45,
        fin: 0.0,
      );
      expect(bajadaParcial.length, LogicaModoNocheAudio.pasosRampa);
      expect(bajadaParcial.first, lessThan(0.45));
      expect(bajadaParcial.last, 0.0);
    });
  });
}
