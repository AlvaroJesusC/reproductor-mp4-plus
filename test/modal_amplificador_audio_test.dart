import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/widgets/reproductor/modal_amplificador_audio.dart';

void main() {
  group('ModalAmplificadorAudio', () {
    testWidgets(
      'se acopla a la derecha en horizontal y permite aplicar presets, aviso >150% y restablecer',
      (tester) async {
        tester.view.physicalSize = const Size(840, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        var boostActual = 1.0;
        var boostEnGesto = true;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => ModalAmplificadorAudio.mostrar(
                    context,
                    boostActual: boostActual,
                    boostEnGestoHabilitado: boostEnGesto,
                    alCambiarBoost: (v) => boostActual = v,
                    alCambiarBoostEnGesto: (v) => boostEnGesto = v,
                  ),
                  child: const Text('Abrir Amplificador'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Amplificador'));
        await tester.pumpAndSettle();

        final rect = tester.getRect(find.byType(ModalAmplificadorAudio));
        expect(rect.right, closeTo(840.0, 0.5));
        expect(rect.left, greaterThan(510.0));
        expect(find.text('Amplificador de Audio'), findsOneWidget);
        expect(find.text('0.0 dB'), findsOneWidget);

        // Seleccionar preset 150%
        await tester.tap(find.text('150%'));
        await tester.pumpAndSettle();
        expect(boostActual, closeTo(1.5, 0.001));
        expect(find.text('+10.6 dB'), findsOneWidget);
        expect(find.text('Boost activo'), findsOneWidget);

        // Seleccionar preset 175% muestra aviso de precaución
        await tester.tap(find.text('175%'));
        await tester.pumpAndSettle();
        expect(boostActual, closeTo(1.75, 0.001));
        expect(find.text('Boost alto'), findsOneWidget);
        expect(
          find.textContaining('distorsionar en altavoces'),
          findsOneWidget,
        );

        // Restablecer a Normal (100%)
        await tester.tap(find.text('Normal'));
        await tester.pumpAndSettle();
        expect(boostActual, 1.0);
        expect(find.text('0.0 dB'), findsOneWidget);

        // Desactivar boost en gesto
        await tester.tap(find.text('Boost en gesto de volumen'));
        await tester.pumpAndSettle();
        expect(boostEnGesto, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'se acopla en la parte inferior en vertical sin tapar la mitad superior',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => ModalAmplificadorAudio.mostrar(
                    context,
                    boostActual: 1.25,
                    boostEnGestoHabilitado: true,
                    alCambiarBoost: (_) {},
                    alCambiarBoostEnGesto: (_) {},
                  ),
                  child: const Text('Abrir Amplificador'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Amplificador'));
        await tester.pumpAndSettle();

        final rect = tester.getRect(find.byType(ModalAmplificadorAudio));
        expect(rect.bottom, closeTo(844.0, 0.5));
        expect(rect.top, greaterThan(360.0));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
