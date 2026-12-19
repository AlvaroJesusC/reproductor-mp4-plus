import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/modelos/modelo_config_glassmorphism.dart';
import 'package:reproductormp4/servicios/servicio_preferencias.dart';
import 'package:reproductormp4/widgets/modal_glassmorphism.dart';
import 'package:reproductormp4/widgets/superficie_glass.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ServicioPreferencias.reiniciarInstanciaParaPruebas();
  });

  group('ConfigGlassmorphism', () {
    test('normaliza valores fuera de rango o no finitos', () {
      const bajo = ConfigGlassmorphism(intensidad: -1.0);
      const alto = ConfigGlassmorphism(intensidad: 9.0);
      const nan = ConfigGlassmorphism(intensidad: double.nan);
      const inf = ConfigGlassmorphism(intensidad: double.infinity);

      expect(bajo.normalizar().intensidad, ConfigGlassmorphism.intensidadMin);
      expect(alto.normalizar().intensidad, ConfigGlassmorphism.intensidadMax);
      expect(
        nan.normalizar().intensidad,
        ConfigGlassmorphism.intensidadPorDefecto,
      );
      expect(
        inf.normalizar().intensidad,
        ConfigGlassmorphism.intensidadPorDefecto,
      );
    });

    test('activoPara respeta interruptor maestro y sub-interruptor de botones', () {
      const todoActivo = ConfigGlassmorphism(
        activo: true,
        aplicarEnBotonesReproductor: true,
      );
      expect(todoActivo.activoPara(esBotonReproductor: false), isTrue);
      expect(todoActivo.activoPara(esBotonReproductor: true), isTrue);

      const soloChrome = ConfigGlassmorphism(
        activo: true,
        aplicarEnBotonesReproductor: false,
      );
      expect(soloChrome.activoPara(esBotonReproductor: false), isTrue);
      expect(soloChrome.activoPara(esBotonReproductor: true), isFalse);

      const desactivado = ConfigGlassmorphism(
        activo: false,
        aplicarEnBotonesReproductor: true,
      );
      expect(desactivado.activoPara(esBotonReproductor: false), isFalse);
      expect(desactivado.activoPara(esBotonReproductor: true), isFalse);
    });

    test('serializa y deserializa JSON preservando todos los campos', () {
      const original = ConfigGlassmorphism(
        activo: false,
        aplicarEnBotonesReproductor: false,
        intensidad: 0.80,
      );
      final restaurado = ConfigGlassmorphism.desdeJson(original.aJson());
      expect(restaurado, original);
      expect(restaurado.resumenCorto, 'Off');
    });

    test('persiste y recupera en ServicioPreferencias', () async {
      const nueva = ConfigGlassmorphism(
        activo: true,
        aplicarEnBotonesReproductor: false,
        intensidad: 0.25,
      );
      await ServicioPreferencias.guardarConfigGlassmorphism(nueva);
      expect(ServicioPreferencias.configGlassmorphismNotifier.value, nueva);

      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      final cargada = await ServicioPreferencias.obtenerConfigGlassmorphism();
      expect(cargada, nueva);
      expect(ServicioPreferencias.configGlassmorphismNotifier.value, nueva);
    });

    test('mantiene sigmaBlur ligero y acotado para fluidez a 120/144 Hz', () {
      final minSigma = const ConfigGlassmorphism(
        intensidad: ConfigGlassmorphism.intensidadMin,
      ).sigmaBlur;
      final maxSigma = const ConfigGlassmorphism(
        intensidad: ConfigGlassmorphism.intensidadMax,
      ).sigmaBlur;

      expect(minSigma, greaterThanOrEqualTo(3.5));
      expect(maxSigma, lessThanOrEqualTo(10.5));
    });
  });

  group('SuperficieGlass', () {
    testWidgets(
      'monta BackdropFilter en barra/mini-reproductor y lo omite al desactivar',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SuperficieGlass(
                esBotonReproductor: false,
                child: Text('Barra'),
              ),
            ),
          ),
        );

        expect(find.byType(BackdropFilter), findsOneWidget);

        ServicioPreferencias.configGlassmorphismNotifier.value =
            const ConfigGlassmorphism(activo: false);
        await tester.pump();
        expect(find.byType(BackdropFilter), findsNothing);

        ServicioPreferencias.configGlassmorphismNotifier.value =
            ConfigGlassmorphism.porDefecto;
        await tester.pump();
        expect(find.byType(BackdropFilter), findsOneWidget);
      },
    );

    testWidgets(
      'botones del reproductor usan cristal óptico sin BackdropFilter para evitar lag y artefactos en fade',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SuperficieGlass(
                esBotonReproductor: true,
                colorRespaldo: Colors.transparent,
                child: Text('Play'),
              ),
            ),
          ),
        );

        // Nunca monta BackdropFilter sobre video (0 lag y 0 pop-in dentro de AnimatedOpacity)
        expect(find.byType(BackdropFilter), findsNothing);
        final decoracionActiva = tester
            .widget<DecoratedBox>(find.byType(DecoratedBox).first)
            .decoration as BoxDecoration;
        expect(decoracionActiva.gradient, isNotNull);

        // Al desactivar en botones del reproductor vuelve al respaldo sin gradiente
        ServicioPreferencias.configGlassmorphismNotifier.value =
            const ConfigGlassmorphism(
              activo: true,
              aplicarEnBotonesReproductor: false,
            );
        await tester.pump();
        final decoracionRespaldo = tester
            .widget<DecoratedBox>(find.byType(DecoratedBox).first)
            .decoration as BoxDecoration;
        expect(decoracionRespaldo.gradient, isNull);
        expect(decoracionRespaldo.color, Colors.transparent);
      },
    );

    testWidgets('soporta borde superior personalizado sin recorte redondeado', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SuperficieGlass(
              borderRadius: BorderRadius.zero,
              recortarContenido: false,
              bordeActivo: Border(
                top: BorderSide(color: Colors.white24, width: 1.0),
              ),
              child: Text('Barra'),
            ),
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.byType(ClipRect), findsOneWidget);
    });
  });

  group('ModalGlassmorphism', () {
    testWidgets('permite desactivar, alternar botones y elegir preset', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: ModalGlassmorphism())),
      );

      expect(find.text('Glassmorphism UI'), findsOneWidget);
      expect(find.text('Activar efecto Glassmorphism'), findsOneWidget);
      expect(find.text('En botones del reproductor'), findsOneWidget);

      // Seleccionar preset Cristal · 80%
      await tester.ensureVisible(find.text('Cristal · 80%'));
      await tester.tap(find.text('Cristal · 80%'));
      await tester.pump();
      expect(
        ServicioPreferencias.configGlassmorphismNotifier.value.porcentaje,
        80,
      );

      // Desactivar en botones del reproductor
      await tester.ensureVisible(find.text('En botones del reproductor'));
      await tester.tap(find.text('En botones del reproductor'));
      await tester.pump();
      expect(
        ServicioPreferencias
            .configGlassmorphismNotifier
            .value
            .aplicarEnBotonesReproductor,
        isFalse,
      );

      // Desactivar por completo el efecto
      await tester.ensureVisible(find.text('Activar efecto Glassmorphism'));
      await tester.tap(find.text('Activar efecto Glassmorphism'));
      await tester.pump();
      expect(
        ServicioPreferencias.configGlassmorphismNotifier.value.activo,
        isFalse,
      );
    });
  });
}
