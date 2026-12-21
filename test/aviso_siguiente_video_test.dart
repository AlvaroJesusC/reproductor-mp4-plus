import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/constantes/temas_app.dart';
import 'package:reproductormp4/modelos/modelo_aviso_siguiente_video.dart';
import 'package:reproductormp4/modelos/modelo_video.dart';
import 'package:reproductormp4/pantallas/pestanas/pestana_ajustes.dart';
import 'package:reproductormp4/servicios/servicio_preferencias.dart';
import 'package:reproductormp4/widgets/modal_aviso_siguiente_video.dart';
import 'package:reproductormp4/widgets/reproductor/aviso_siguiente_video.dart';
import 'package:shared_preferences/shared_preferences.dart';

// PNG 1x1 válido transparente para probar decodificación real de Image.memory.
final Uint8List _pngMinimoValido = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

ModeloVideo _videoEjemplo({int duracionMs = 1440000}) {
  return ModeloVideo(
    id: 'ep_02',
    ruta: '/storage/emulated/0/Movies/Episodio_02.mp4',
    nombre: 'Episodio 02 - El Despertar.mp4',
    nombreSinExtension: 'Episodio 02 - El Despertar',
    carpetaContenedora: '/storage/emulated/0/Movies',
    extension: 'mp4',
    tamanoBytes: 120 * 1024 * 1024,
    fechaModificacion: DateTime(2026, 5, 10),
    duracionTotalMs: duracionMs,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ServicioPreferencias.reiniciarInstanciaParaPruebas();
  });

  group('ConfigAvisoSiguienteVideo lógica y persistencia', () {
    test('tiene valores por defecto de 4 min, arriba derecha, 8 frames y 2.0 s', () {
      const cfg = ConfigAvisoSiguienteVideo.porDefecto;
      expect(cfg.activo, isTrue);
      expect(cfg.segundosAntesDelFinal, 240);
      expect(cfg.etiquetaTiempoAntes, '4 min');
      expect(cfg.posicion, PosicionAvisoSiguiente.arribaDerecha);
      expect(cfg.cantidadFrames, 8);
      expect(cfg.segundosPorFrame, 2.0);
      expect(cfg.duracionTotalAnuncio, const Duration(seconds: 18));
      expect(cfg.etiquetaDuracionTotal, '18 s');
    });

    test('persiste, normaliza e hidrata en cargarPreferenciasAvanzadas', () async {
      const personalizada = ConfigAvisoSiguienteVideo(
        activo: true,
        segundosAntesDelFinal: 150,
        posicion: PosicionAvisoSiguiente.abajoIzquierda,
        cantidadFrames: 12,
        segundosPorFrame: 1.5,
      );
      await ServicioPreferencias.guardarConfigAvisoSiguiente(personalizada);
      expect(
        ServicioPreferencias.configAvisoSiguienteNotifier.value,
        personalizada,
      );

      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      await ServicioPreferencias.cargarPreferenciasAvanzadas();
      final recuperada =
          ServicioPreferencias.configAvisoSiguienteNotifier.value;
      expect(recuperada, personalizada);
      expect(recuperada.etiquetaTiempoAntes, '2 min 30 s');
      expect(recuperada.duracionTotalAnuncio, const Duration(seconds: 20));
    });

    test('debeDispararAviso respeta umbral de 4 min, límite 35% en clips cortos y últimos 6 s', () {
      const cfg = ConfigAvisoSiguienteVideo.porDefecto; // 240 s
      const dur24Min = 24 * 60 * 1000;

      // Falta 5 min -> no dispara todavía
      expect(
        ConfigAvisoSiguienteVideo.debeDispararAviso(
          posicionMs: 19 * 60 * 1000,
          duracionMs: dur24Min,
          config: cfg,
        ),
        isFalse,
      );
      // Falta exactamente 4 min -> dispara
      expect(
        ConfigAvisoSiguienteVideo.debeDispararAviso(
          posicionMs: 20 * 60 * 1000,
          duracionMs: dur24Min,
          config: cfg,
        ),
        isTrue,
      );
      // Últimos 5 s -> no dispara (lo maneja el overlay de autoplay)
      expect(
        ConfigAvisoSiguienteVideo.debeDispararAviso(
          posicionMs: dur24Min - 5000,
          duracionMs: dur24Min,
          config: cfg,
        ),
        isFalse,
      );

      // Clip corto de 2 min (120 s): límite 35% = últimos 42 s
      const dur2Min = 120 * 1000;
      expect(
        ConfigAvisoSiguienteVideo.debeDispararAviso(
          posicionMs: 10 * 1000,
          duracionMs: dur2Min,
          config: cfg,
        ),
        isFalse,
      );
      expect(
        ConfigAvisoSiguienteVideo.debeDispararAviso(
          posicionMs: 85 * 1000,
          duracionMs: dur2Min,
          config: cfg,
        ),
        isTrue,
      );

      // Desactivado -> nunca dispara
      expect(
        ConfigAvisoSiguienteVideo.debeDispararAviso(
          posicionMs: 20 * 60 * 1000,
          duracionMs: dur24Min,
          config: cfg.copiarCon(activo: false),
        ),
        isFalse,
      );
    });

    test('generarTimestampsAleatorios devuelve N marcas dentro del rango útil del video', () {
      const duracionMs = 600000; // 10 min
      final marcas = ConfigAvisoSiguienteVideo.generarTimestampsAleatorios(
        duracionMs: duracionMs,
        cantidad: 12,
        random: math.Random(42),
      );
      expect(marcas.length, 12);
      for (final ms in marcas) {
        expect(ms, greaterThanOrEqualTo(48000)); // >= 8%
        expect(ms, lessThanOrEqualTo(528000)); // <= 88%
      }
      // Variedad real: todas las marcas distintas
      expect(marcas.toSet().length, 12);
    });
  });

  group('ModalAvisoSiguienteVideo desde PestanaAjustes', () {
    testWidgets(
      'se abre desde Ajustes, cambia posición/interruptor y restablece sin overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: TemasApp.temaOscuroCine,
            home: Scaffold(
              body: PestanaAjustes(
                alElegirOrdenPredeterminado: () {},
                alCalibrarOpacidadPaneles: () {},
                alBuscarActualizaciones: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Aviso "A continuación"'),
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('4 min · 8f'), findsOneWidget);

        await tester.tap(find.text('Aviso "A continuación"'));
        await tester.pumpAndSettle();
        expect(find.byType(ModalAvisoSiguienteVideo), findsOneWidget);
        expect(find.text('4 min'), findsOneWidget);
        expect(find.text('8 imágenes'), findsOneWidget);
        expect(find.text('2.0 s'), findsOneWidget);

        // Cambiar posición a Abajo izq.
        await tester.tap(find.text('Abajo izq.'));
        await tester.pump();
        expect(
          ServicioPreferencias.configAvisoSiguienteNotifier.value.posicion,
          PosicionAvisoSiguiente.abajoIzquierda,
        );

        // Restablecer vuelve a Arriba der.
        await tester.tap(find.text('Restablecer'));
        await tester.pump();
        expect(
          ServicioPreferencias.configAvisoSiguienteNotifier.value,
          ConfigAvisoSiguienteVideo.porDefecto,
        );

        await tester.tap(find.text('Listo'));
        await tester.pumpAndSettle();
        expect(find.byType(ModalAvisoSiguienteVideo), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('AvisoSiguienteVideo widget en reproductor', () {
    testWidgets(
      'presenta N frames aleatorios y se cierra automáticamente 2 s tras el último',
      (tester) async {
        tester.view.physicalSize = const Size(840, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final timestampsSolicitados = <int>[];
        var cicloFinalizado = false;
        var saltoSiguiente = false;

        const configRapida = ConfigAvisoSiguienteVideo(
          activo: true,
          segundosAntesDelFinal: 240,
          posicion: PosicionAvisoSiguiente.arribaDerecha,
          cantidadFrames: 4,
          segundosPorFrame: 0.5,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemasApp.temaOscuroCine,
            home: Scaffold(
              backgroundColor: Colors.black,
              body: Stack(
                children: [
                  AvisoSiguienteVideo(
                    siguienteVideo: _videoEjemplo(),
                    configuracion: configRapida,
                    controlesVisibles: false,
                    esHorizontal: true,
                    generadorAleatorio: math.Random(7),
                    extractorFrame: (ruta, ms) async {
                      timestampsSolicitados.add(ms);
                      return _pngMinimoValido;
                    },
                    alReproducirSiguiente: () => saltoSiguiente = true,
                    alCerrar: () {},
                    alFinalizarCiclo: () => cicloFinalizado = true,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('A CONTINUACIÓN'), findsOneWidget);
        expect(find.text('Episodio 02 - El Despertar'), findsOneWidget);
        expect(find.text('1/4'), findsOneWidget);
        expect(timestampsSolicitados.length, 4);

        // Posicionado en la esquina superior derecha
        final rectTarjeta = tester.getRect(find.byType(AvisoSiguienteVideo));
        expect(rectTarjeta.right, greaterThan(780.0));
        expect(rectTarjeta.top, lessThan(40.0));

        // Avanza por los 4 frames (4 * 500ms = 2.0s)
        await tester.pump(const Duration(milliseconds: 520));
        expect(find.text('2/4'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('3/4'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('4/4'), findsOneWidget);

        // Al terminar el último frame aún debe permanecer 2 segundos antes de cerrarse
        await tester.pump(const Duration(milliseconds: 600));
        expect(cicloFinalizado, isFalse);

        // Tras los 2 segundos finales + animación de salida, notifica fin de ciclo
        await tester.pump(const Duration(milliseconds: 2200));
        await tester.pumpAndSettle();
        expect(cicloFinalizado, isTrue);
        expect(saltoSiguiente, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('permite saltar al siguiente video al tocar o descartar con X', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var salto = false;
      var cerrado = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: TemasApp.temaOscuroCine,
          home: Scaffold(
            backgroundColor: Colors.black,
            body: Stack(
              children: [
                AvisoSiguienteVideo(
                  siguienteVideo: _videoEjemplo(),
                  configuracion: ConfigAvisoSiguienteVideo.porDefecto.copiarCon(
                    posicion: PosicionAvisoSiguiente.abajoIzquierda,
                  ),
                  controlesVisibles: true,
                  esHorizontal: false,
                  extractorFrame: (_, _) async => _pngMinimoValido,
                  alReproducirSiguiente: () => salto = true,
                  alCerrar: () => cerrado = true,
                  alFinalizarCiclo: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Episodio 02 - El Despertar'));
      await tester.pump();
      expect(salto, isTrue);

      await tester.tap(find.byTooltip('Ocultar aviso'));
      await tester.pumpAndSettle();
      expect(cerrado, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'usa framesPrecargados directamente sin invocar extracción en vivo',
      (tester) async {
        tester.view.physicalSize = const Size(840, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        var llamadasExtractor = 0;
        var cicloFinalizado = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: TemasApp.temaOscuroCine,
            home: Scaffold(
              backgroundColor: Colors.black,
              body: Stack(
                children: [
                  AvisoSiguienteVideo(
                    siguienteVideo: _videoEjemplo(),
                    configuracion: const ConfigAvisoSiguienteVideo(
                      cantidadFrames: 4,
                      segundosPorFrame: 0.5,
                    ),
                    controlesVisibles: false,
                    esHorizontal: true,
                    framesPrecargados: List<Uint8List>.filled(
                      4,
                      _pngMinimoValido,
                    ),
                    extractorFrame: (_, _) async {
                      llamadasExtractor++;
                      return _pngMinimoValido;
                    },
                    alReproducirSiguiente: () {},
                    alCerrar: () {},
                    alFinalizarCiclo: () => cicloFinalizado = true,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        expect(llamadasExtractor, 0);
        expect(find.text('1/4'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 1600));
        expect(find.text('4/4'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 2600));
        await tester.pumpAndSettle();
        expect(cicloFinalizado, isTrue);
        expect(llamadasExtractor, 0);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
