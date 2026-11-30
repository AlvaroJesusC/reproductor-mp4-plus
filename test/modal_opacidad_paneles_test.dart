import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/modelos/modelo_opciones_reproduccion.dart';
import 'package:reproductormp4/servicios/servicio_preferencias.dart';
import 'package:reproductormp4/widgets/modal_opacidad_paneles.dart';
import 'package:reproductormp4/widgets/reproductor/modal_aspecto.dart';
import 'package:reproductormp4/widgets/reproductor/panel_acoplado_reproductor.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ServicioPreferencias.reiniciarInstanciaParaPruebas();
  });

  group('ServicioPreferencias opacidad de paneles', () {
    test('usa 65% por defecto, acota valores fuera de rango y persiste', () async {
      final inicial = await ServicioPreferencias.obtenerOpacidadPaneles();
      expect(inicial, ServicioPreferencias.opacidadPanelesPorDefecto);

      await ServicioPreferencias.guardarOpacidadPaneles(0.30);
      expect(ServicioPreferencias.opacidadPanelesNotifier.value, closeTo(0.30, 0.001));

      // Acotar valores extremos
      expect(
        ServicioPreferencias.normalizarOpacidadPaneles(0.02),
        ServicioPreferencias.opacidadPanelesMin,
      );
      expect(
        ServicioPreferencias.normalizarOpacidadPaneles(1.5),
        ServicioPreferencias.opacidadPanelesMax,
      );

      // Reconstruir instancia para verificar persistencia en SharedPreferences
      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      final recuperada = await ServicioPreferencias.obtenerOpacidadPaneles();
      expect(recuperada, closeTo(0.30, 0.001));
    });
  });

  group('ModalOpacidadPaneles', () {
    testWidgets(
      'permite elegir presets, restablecer y actualiza en vivo la opacidad de los paneles',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => ModalOpacidadPaneles.mostrar(context),
                  child: const Text('Calibrar'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Calibrar'));
        await tester.pumpAndSettle();

        expect(find.text('Opacidad de paneles'), findsOneWidget);
        expect(find.text('65%'), findsOneWidget);
        expect(find.text('Vista previa'), findsOneWidget);

        // Elegir preset "Cristal · 25%"
        await tester.tap(find.text('Cristal · 25%'));
        await tester.pumpAndSettle();

        expect(find.text('25%'), findsOneWidget);
        expect(ServicioPreferencias.opacidadPanelesNotifier.value, closeTo(0.25, 0.001));

        // Restablecer vuelve al 65% por defecto
        await tester.tap(find.text('Restablecer'));
        await tester.pumpAndSettle();

        expect(find.text('65%'), findsOneWidget);
        expect(
          ServicioPreferencias.opacidadPanelesNotifier.value,
          closeTo(ServicioPreferencias.opacidadPanelesPorDefecto, 0.001),
        );

        // Seleccionar Sutil 45% y confirmar con Listo
        await tester.tap(find.text('Sutil · 45%'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Listo'));
        await tester.pumpAndSettle();

        expect(find.byType(ModalOpacidadPaneles), findsNothing);
        expect(ServicioPreferencias.opacidadPanelesNotifier.value, closeTo(0.45, 0.001));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'los paneles del reproductor reflejan en vivo el alfa calibrado en su contenedor',
      (tester) async {
        tester.view.physicalSize = const Size(840, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await ServicioPreferencias.guardarOpacidadPaneles(0.30);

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

        final contenedor = tester.widgetList<Container>(
          find.descendant(
            of: find.byType(PanelAcopladoReproductor),
            matching: find.byType(Container),
          ),
        ).firstWhere(
          (c) => c.decoration is BoxDecoration &&
              (c.decoration! as BoxDecoration).color != null,
        );

        final colorAplicado = (contenedor.decoration! as BoxDecoration).color!;
        expect(colorAplicado.a, closeTo(0.30, 0.02));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
