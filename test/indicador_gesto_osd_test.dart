import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/modelos/modelo_opciones_reproduccion.dart';
import 'package:reproductormp4/servicios/acumulador_salto_rapido.dart';
import 'package:reproductormp4/widgets/reproductor/indicador_gesto_osd.dart';
import 'package:reproductormp4/widgets/superficie_glass.dart';

void main() {
  Finder buscarFadesDelOsd() => find.descendant(
    of: find.byType(IndicadorGestoOSD),
    matching: find.byType(FadeTransition),
  );

  testWidgets(
    'barra de brillo anima entrada y salida preservando su ultimo porcentaje',
    (tester) async {
      var tipo = TipoGestoOSD.ninguno;
      var valor = 0.0;
      late StateSetter actualizar;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                actualizar = setState;
                return IndicadorGestoOSD(tipoGesto: tipo, valor: valor);
              },
            ),
          ),
        ),
      );

      // Oculto inicialmente sin capas animadas activas dentro del OSD
      expect(buscarFadesDelOsd(), findsNothing);

      // Activa brillo al 80%
      actualizar(() {
        tipo = TipoGestoOSD.brillo;
        valor = 0.8;
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));

      final fadeEnEntrada = tester.widget<FadeTransition>(buscarFadesDelOsd());
      expect(fadeEnEntrada.opacity.value, greaterThan(0.0));
      expect(fadeEnEntrada.opacity.value, lessThan(1.0));
      expect(find.text('80%'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(
        tester.widget<FadeTransition>(buscarFadesDelOsd()).opacity.value,
        1.0,
      );

      // Al ocultar, incluso si valor cambia (como ocurre al volver a ninguno),
      // mantiene 80% durante la salida y desmonta al finalizar.
      actualizar(() {
        tipo = TipoGestoOSD.ninguno;
        valor = 0.25;
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 95));

      expect(find.text('80%'), findsOneWidget);
      expect(find.text('25%'), findsNothing);
      final fadeEnSalida = tester.widget<FadeTransition>(buscarFadesDelOsd());
      expect(fadeEnSalida.opacity.value, lessThan(1.0));
      expect(fadeEnSalida.opacity.value, greaterThan(0.0));

      await tester.pumpAndSettle();
      expect(buscarFadesDelOsd(), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'barra de volumen anima entrada, permite cambio fluido a brillo y se oculta',
    (tester) async {
      var tipo = TipoGestoOSD.volumen;
      var valor = 0.65;
      late StateSetter actualizar;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                actualizar = setState;
                return IndicadorGestoOSD(tipoGesto: tipo, valor: valor);
              },
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('65%'), findsOneWidget);
      expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);

      // Cambio directo de volumen a brillo: ambas barras cruzan entrada/salida
      actualizar(() {
        tipo = TipoGestoOSD.brillo;
        valor = 0.4;
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));

      expect(buscarFadesDelOsd(), findsNWidgets(2));
      expect(find.text('65%'), findsOneWidget);
      expect(find.text('40%'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(buscarFadesDelOsd(), findsOneWidget);
      expect(find.text('40%'), findsOneWidget);
      expect(find.text('65%'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'barras de volumen y brillo son más altas manteniendo el ancho de 44px en vertical y horizontal',
    (tester) async {
      // Caso vertical (teléfono moderno)
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: IndicadorGestoOSD(
              tipoGesto: TipoGestoOSD.brillo,
              valor: 0.7,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tamanoVertical = tester.getSize(
        find.descendant(
          of: find.byType(ScaleTransition),
          matching: find.byType(SuperficieGlass),
        ).first,
      );
      expect(tamanoVertical.width, closeTo(44.0, 0.1));
      expect(tamanoVertical.height, greaterThanOrEqualTo(240.0));
      expect(tamanoVertical.height, lessThanOrEqualTo(276.0));
      expect(tester.takeException(), isNull);

      // Caso horizontal compacto (pantalla completa)
      tester.view.physicalSize = const Size(800, 360);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: IndicadorGestoOSD(
              tipoGesto: TipoGestoOSD.volumen,
              valor: 0.85,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tamanoHorizontal = tester.getSize(
        find.descendant(
          of: find.byType(ScaleTransition),
          matching: find.byType(SuperficieGlass),
        ).first,
      );
      expect(tamanoHorizontal.width, closeTo(44.0, 0.1));
      expect(tamanoHorizontal.height, greaterThanOrEqualTo(214.0));
      expect(tamanoHorizontal.height, lessThanOrEqualTo(260.0));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'barra de volumen muestra modo BOOST (>100%) con icono, etiqueta y porcentaje hasta 200%',
    (tester) async {
      tester.view.physicalSize = const Size(840, 390);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: IndicadorGestoOSD(
              tipoGesto: TipoGestoOSD.volumen,
              valor: 1.65,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('BOOST'), findsOneWidget);
      expect(find.text('165%'), findsOneWidget);
      expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'salto rápido +10s/-10s usa pastilla minimalista lateral sin tapar el centro',
    (tester) async {
      tester.view.physicalSize = const Size(840, 390);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: IndicadorGestoOSD(
              tipoGesto: TipoGestoOSD.posicionTiempo,
              diferenciaSegundos: 30,
              posicionObjetivoMs: 90000,
              duracionTotalMs: 600000,
              esSaltoRapido: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('+30s'), findsOneWidget);
      expect(find.byIcon(Icons.fast_forward_rounded), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      final rectDerecha = tester.getRect(find.text('+30s'));
      expect(rectDerecha.center.dx, greaterThan(540.0));
      expect(rectDerecha.height, lessThan(36.0));

      // Retroceso aparece en el tercio izquierdo
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: IndicadorGestoOSD(
              tipoGesto: TipoGestoOSD.posicionTiempo,
              diferenciaSegundos: -20,
              posicionObjetivoMs: 40000,
              duracionTotalMs: 600000,
              esSaltoRapido: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('-20s'), findsOneWidget);
      final rectIzquierda = tester.getRect(find.text('-20s'));
      expect(rectIzquierda.center.dx, lessThan(300.0));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'arrastre horizontal muestra pastilla superior compacta dejando libre el centro',
    (tester) async {
      tester.view.physicalSize = const Size(840, 390);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: IndicadorGestoOSD(
              tipoGesto: TipoGestoOSD.posicionTiempo,
              diferenciaSegundos: 15,
              posicionObjetivoMs: 75000,
              duracionTotalMs: 600000,
              esSaltoRapido: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('+15s'), findsOneWidget);
      expect(find.text('01:15 / 10:00'), findsOneWidget);
      final rect = tester.getRect(find.text('+15s'));
      expect(rect.top, lessThan(60.0));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'doble toque + toques consecutivos acumulan +10s/+20s/+30s/+40s al desactivar todos los callbacks de doble toque en ráfaga',
    (tester) async {
      tester.view.physicalSize = const Size(840, 390);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final acumulador = AcumuladorSaltoRapido(
        ventanaAcumulacion: const Duration(milliseconds: 1150),
      );
      final enRafaga = ValueNotifier<bool>(false);
      addTearDown(enRafaga.dispose);

      TapDownDetails? ultimoDetalle;
      int deltaAcumulado = 0;

      void saltar(int delta) {
        final res = acumulador.registrarSalto(
          deltaSegundos: delta,
          posicionActualMotorMs: 30000,
          duracionTotalMs: 600000,
        );
        deltaAcumulado = res.deltaAcumuladoSegundos;
        enRafaga.value = true;
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable: enRafaga,
              builder: (context, rafaga, child) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) {
                    if (rafaga && acumulador.estaActivo()) {
                      saltar(10);
                    }
                  },
                  onDoubleTapDown: rafaga
                      ? null
                      : (details) => ultimoDetalle = details,
                  onDoubleTap: rafaga
                      ? null
                      : () {
                          if (ultimoDetalle != null) {
                            ultimoDetalle = null;
                            saltar(10);
                          }
                        },
                  onDoubleTapCancel: rafaga
                      ? null
                      : () => ultimoDetalle = null,
                  child: child,
                );
              },
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );

      const puntoDerecho = Offset(680, 200);
      // Doble toque inicial -> +10s
      await tester.tapAt(puntoDerecho);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(puntoDerecho);
      await tester.pump();
      expect(deltaAcumulado, 10);

      // Toques 3, 4 y 5 rápidos -> acumulan inmediatamente +20s, +30s, +40s
      await tester.pump(const Duration(milliseconds: 140));
      await tester.tapAt(puntoDerecho);
      await tester.pump();
      expect(deltaAcumulado, 20);

      await tester.pump(const Duration(milliseconds: 140));
      await tester.tapAt(puntoDerecho);
      await tester.pump();
      expect(deltaAcumulado, 30);

      await tester.pump(const Duration(milliseconds: 140));
      await tester.tapAt(puntoDerecho);
      await tester.pump();
      expect(deltaAcumulado, 40);
      expect(tester.takeException(), isNull);
    },
  );
}
