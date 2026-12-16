import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/constantes/colores_app.dart';
import 'package:reproductormp4/constantes/temas_app.dart';
import 'package:reproductormp4/modelos/modelo_paleta_acento.dart';
import 'package:reproductormp4/pantallas/pestanas/pestana_ajustes.dart';
import 'package:reproductormp4/servicios/servicio_preferencias.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ServicioPreferencias.reiniciarInstanciaParaPruebas();
  });

  group('PaletaAcentoApp y persistencia', () {
    test('usa Rojo Cine por defecto y persiste la paleta seleccionada', () async {
      final inicial = await ServicioPreferencias.obtenerPaletaAcento();
      expect(inicial, PaletaAcentoApp.rojoCine);
      expect(ColoresApp.acentoPrimario, PaletaAcentoApp.rojoCine.acentoPrimario);

      await ServicioPreferencias.guardarPaletaAcento(
        PaletaAcentoApp.azulElectrico,
      );
      expect(
        ServicioPreferencias.paletaAcentoNotifier.value,
        PaletaAcentoApp.azulElectrico,
      );
      expect(
        ColoresApp.acentoPrimario,
        PaletaAcentoApp.azulElectrico.acentoPrimario,
      );

      // Simular reinicio de app y verificar restauración
      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      final restaurada = await ServicioPreferencias.obtenerPaletaAcento();
      expect(restaurada, PaletaAcentoApp.azulElectrico);
      expect(
        ColoresApp.acentoPrimario,
        PaletaAcentoApp.azulElectrico.acentoPrimario,
      );
    });

    test('desdeClave devuelve porDefecto ante claves nulas o desconocidas', () {
      expect(PaletaAcentoApp.desdeClave(null), PaletaAcentoApp.porDefecto);
      expect(PaletaAcentoApp.desdeClave(''), PaletaAcentoApp.porDefecto);
      expect(
        PaletaAcentoApp.desdeClave('color_inexistente'),
        PaletaAcentoApp.porDefecto,
      );
      expect(
        PaletaAcentoApp.desdeClave('violeta_nocturno'),
        PaletaAcentoApp.violetaNocturno,
      );
    });
  });

  group('Ventana emergente de Color de acento en Ajustes', () {
    testWidgets(
      'abre la ventana emergente desde Ajustes y aplica el color en vivo',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ValueListenableBuilder<PaletaAcentoApp>(
            valueListenable: ServicioPreferencias.paletaAcentoNotifier,
            builder: (context, paleta, _) {
              ColoresApp.establecerPaleta(paleta);
              return MaterialApp(
                theme: TemasApp.temaOscuroCine,
                home: Scaffold(
                  body: PestanaAjustes(
                    alElegirOrdenPredeterminado: () {},
                    alCalibrarOpacidadPaneles: () {},
                    alBuscarActualizaciones: () {},
                  ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Color de acento'), findsOneWidget);

        // Abrir ventana emergente
        await tester.tap(find.text('Color de acento'));
        await tester.pumpAndSettle();

        // Verificar que las propuestas de color aparecen en el diálogo
        expect(find.text('Rojo Cine'), findsOneWidget);
        expect(find.text('Azul Eléctrico'), findsOneWidget);
        expect(find.text('Violeta Nocturno'), findsOneWidget);
        expect(find.text('Blanco Monocromo'), findsOneWidget);

        // Seleccionar Azul Eléctrico y comprobar cambio inmediato
        await tester.tap(find.text('Azul Eléctrico'));
        await tester.pumpAndSettle();
        expect(
          ServicioPreferencias.paletaAcentoNotifier.value,
          PaletaAcentoApp.azulElectrico,
        );
        expect(
          ColoresApp.acentoPrimario,
          PaletaAcentoApp.azulElectrico.acentoPrimario,
        );

        // Cerrar con botón Listo
        await tester.tap(find.text('Listo'));
        await tester.pumpAndSettle();
        expect(find.text('Listo'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
