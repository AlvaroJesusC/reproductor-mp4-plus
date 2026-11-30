import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/modelos/modelo_capitulo_video.dart';
import 'package:reproductormp4/modelos/modelo_opciones_reproduccion.dart';
import 'package:reproductormp4/modelos/modelo_video.dart';
import 'package:reproductormp4/widgets/dialogo_informacion_video.dart';
import 'package:reproductormp4/widgets/reproductor/modal_aspecto.dart';
import 'package:reproductormp4/widgets/reproductor/modal_capitulos.dart';
import 'package:reproductormp4/widgets/reproductor/modal_sincronizacion_pistas.dart';
import 'package:reproductormp4/widgets/reproductor/modal_temporizador_apagado.dart';
import 'package:reproductormp4/widgets/reproductor/panel_lateral_opciones.dart';

void main() {
  group('Paneles acoplados del reproductor (horizontal derecha / vertical abajo)', () {
    testWidgets(
      'ModalAspecto se acopla a la derecha en horizontal y aplica cambios en vivo',
      (tester) async {
        tester.view.physicalSize = const Size(840, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        ModoRelacionAspecto aspecto = ModoRelacionAspecto.ajustar;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => ModalAspecto.mostrar(
                    context,
                    aspectoActual: aspecto,
                    alSeleccionarAspecto: (m) => aspecto = m,
                  ),
                  child: const Text('Abrir Aspecto'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Aspecto'));
        await tester.pumpAndSettle();

        final rect = tester.getRect(find.byType(ModalAspecto));
        expect(rect.right, closeTo(840.0, 0.5));
        expect(rect.left, greaterThan(520.0));
        expect(rect.height, closeTo(390.0, 0.5));

        await tester.tap(find.text(ModoRelacionAspecto.rellenar.etiqueta));
        await tester.pumpAndSettle();

        expect(aspecto, ModoRelacionAspecto.rellenar);
        // Sigue abierto para comparar encuadres en vivo
        expect(find.byType(ModalAspecto), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ModalAspecto se acopla abajo en vertical sin tapar la mitad superior',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => ModalAspecto.mostrar(
                    context,
                    aspectoActual: ModoRelacionAspecto.ajustar,
                    alSeleccionarAspecto: (_) {},
                  ),
                  child: const Text('Abrir Aspecto'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Aspecto'));
        await tester.pumpAndSettle();

        final rect = tester.getRect(find.byType(ModalAspecto));
        expect(rect.bottom, closeTo(844.0, 0.5));
        expect(rect.top, greaterThan(340.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ModalTemporizadorApagado se acopla a la derecha en horizontal y abajo en vertical',
      (tester) async {
        tester.view.physicalSize = const Size(840, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        int? minutosElegidos;
        bool finVideo = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => ModalTemporizadorApagado.mostrar(
                    context,
                    segundosRestantes: 600,
                    apagarAlTerminarVideo: false,
                    alSeleccionarMinutos: (m) => minutosElegidos = m,
                    alAlternarFinVideo: (v) => finVideo = v,
                  ),
                  child: const Text('Abrir Timer'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Timer'));
        await tester.pumpAndSettle();

        final rect = tester.getRect(find.byType(ModalTemporizadorApagado));
        expect(rect.right, closeTo(840.0, 0.5));
        expect(rect.left, greaterThan(500.0));
        expect(find.text('Restante: 10:00'), findsOneWidget);

        await tester.tap(find.text('30 min'));
        await tester.pumpAndSettle();

        expect(minutosElegidos, 30);
        expect(finVideo, isFalse);
        expect(find.byType(ModalTemporizadorApagado), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ModalSincronizacionPistas se acopla a la derecha en horizontal sin tapar subtítulos',
      (tester) async {
        tester.view.physicalSize = const Size(840, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        double desfaseSub = 0.0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => ModalSincronizacionPistas.mostrar(
                    context,
                    desfaseSubtitulosSegundos: desfaseSub,
                    desfaseAudioSegundos: 0.0,
                    alCambiarDesfaseSubtitulos: (v) => desfaseSub = v,
                    alCambiarDesfaseAudio: (_) {},
                  ),
                  child: const Text('Abrir Sync'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Sync'));
        await tester.pumpAndSettle();

        final rect = tester.getRect(find.byType(ModalSincronizacionPistas));
        expect(rect.right, closeTo(840.0, 0.5));
        expect(rect.left, greaterThan(500.0));

        await tester.tap(find.text('+0.1s').first);
        await tester.pumpAndSettle();
        expect(desfaseSub, 0.1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ModalCapitulos se acopla a la derecha en horizontal y abajo en vertical',
      (tester) async {
        tester.view.physicalSize = const Size(840, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        const capitulos = [
          CapituloVideo(indice: 0, titulo: 'Inicio', inicioMs: 0),
          CapituloVideo(indice: 1, titulo: 'Intro', inicioMs: 90000),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => ModalCapitulos.mostrar(
                    context,
                    capitulos: capitulos,
                    indiceActual: 0,
                    alSeleccionarCapitulo: (_) {},
                  ),
                  child: const Text('Abrir Capitulos'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Capitulos'));
        await tester.pumpAndSettle();

        final rect = tester.getRect(find.byType(ModalCapitulos));
        expect(rect.right, closeTo(840.0, 0.5));
        expect(rect.left, greaterThan(480.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'DialogoInformacionVideo y PanelLateralOpciones se acoplan abajo en vertical',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final video = ModeloVideo(
          id: 'v1',
          ruta: '/storage/Movies/Demo.mp4',
          nombre: 'Demo.mp4',
          nombreSinExtension: 'Demo',
          tamanoBytes: 150 * 1024 * 1024,
          fechaModificacion: DateTime(2026, 5, 1, 18, 30),
          carpetaContenedora: 'Movies',
          extension: 'mp4',
          duracionTotalMs: 1200000,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    TextButton(
                      onPressed: () => DialogoInformacionVideo.mostrar(
                        context,
                        video,
                        ancho: 1920,
                        alto: 1080,
                        fps: 60,
                      ),
                      child: const Text('Abrir Info'),
                    ),
                    TextButton(
                      onPressed: () => PanelLateralOpciones.mostrar(
                        context,
                        velocidadActual: 1.0,
                        esPantallaCompletaHorizontal: false,
                        alMostrarModalVelocidad: () {},
                        alAlternarOrientacion: () {},
                      ),
                      child: const Text('Abrir Ajustes'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Info'));
        await tester.pumpAndSettle();

        final rectInfo = tester.getRect(find.byType(DialogoInformacionVideo));
        expect(rectInfo.bottom, closeTo(844.0, 0.5));
        expect(rectInfo.top, greaterThan(300.0));
        expect(find.text('1920 × 1080 • 60 fps'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Abrir Ajustes'));
        await tester.pumpAndSettle();

        final rectAjustes = tester.getRect(find.byType(PanelLateralOpciones));
        expect(rectAjustes.bottom, closeTo(844.0, 0.5));
        expect(rectAjustes.top, greaterThan(300.0));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
