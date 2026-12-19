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

    test('por defecto desactiva desenfoqueRealGpu para 144 Hz sin lag', () {
      expect(ConfigGlassmorphism.porDefecto.activo, isTrue);
      expect(ConfigGlassmorphism.porDefecto.desenfoqueRealGpu, isFalse);
      expect(
        ConfigGlassmorphism.porDefecto.usaBlurRealPara(
          esBotonReproductor: false,
        ),
        isFalse,
      );
      expect(
        ConfigGlassmorphism.porDefecto.usaBlurRealPara(
          esBotonReproductor: true,
        ),
        isFalse,
      );
    });

    test('activoPara y usaBlurRealPara respetan todos los interruptores', () {
      const soloOptico = ConfigGlassmorphism(
        activo: true,
        aplicarEnBotonesReproductor: true,
        desenfoqueRealGpu: false,
      );
      expect(soloOptico.activoPara(esBotonReproductor: false), isTrue);
      expect(soloOptico.activoPara(esBotonReproductor: true), isTrue);
      expect(soloOptico.usaBlurRealPara(esBotonReproductor: false), isFalse);
      expect(soloOptico.usaBlurRealPara(esBotonReproductor: true), isFalse);

      const conBlurGpu = ConfigGlassmorphism(
        activo: true,
        aplicarEnBotonesReproductor: true,
        desenfoqueRealGpu: true,
      );
      expect(conBlurGpu.usaBlurRealPara(esBotonReproductor: false), isTrue);
      expect(conBlurGpu.usaBlurRealPara(esBotonReproductor: true), isFalse);

      const soloChrome = ConfigGlassmorphism(
        activo: true,
        aplicarEnBotonesReproductor: false,
      );
      expect(soloChrome.activoPara(esBotonReproductor: false), isTrue);
      expect(soloChrome.activoPara(esBotonReproductor: true), isFalse);

      const desactivado = ConfigGlassmorphism(
        activo: false,
        aplicarEnBotonesReproductor: true,
        desenfoqueRealGpu: true,
      );
      expect(desactivado.activoPara(esBotonReproductor: false), isFalse);
      expect(desactivado.activoPara(esBotonReproductor: true), isFalse);
      expect(desactivado.usaBlurRealPara(esBotonReproductor: false), isFalse);
    });

    test('serializa y deserializa JSON preservando compatibilidad', () {
      const original = ConfigGlassmorphism(
        activo: false,
        aplicarEnBotonesReproductor: false,
        desenfoqueRealGpu: true,
        intensidad: 0.80,
      );
      final restaurado = ConfigGlassmorphism.desdeJson(original.aJson());
      expect(restaurado, original);
      expect(restaurado.resumenCorto, 'Off');

      // JSON antiguo sin desenfoqueRealGpu cae por defecto a false (144Hz fluido)
      final legado = ConfigGlassmorphism.desdeJson(
        '{"activo":true,"aplicarEnBotonesReproductor":true,"intensidad":0.55}',
      );
      expect(legado.desenfoqueRealGpu, isFalse);
    });

    test('persiste y recupera en ServicioPreferencias', () async {
      const nueva = ConfigGlassmorphism(
        activo: true,
        aplicarEnBotonesReproductor: false,
        desenfoqueRealGpu: true,
        intensidad: 0.25,
      );
      await ServicioPreferencias.guardarConfigGlassmorphism(nueva);
      expect(ServicioPreferencias.configGlassmorphismNotifier.value, nueva);

      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      final cargada = await ServicioPreferencias.obtenerConfigGlassmorphism();
      expect(cargada, nueva);
      expect(ServicioPreferencias.configGlassmorphismNotifier.value, nueva);
    });

    test('mantiene sigmaBlur ultra-ligero para fluidez a 120/144 Hz', () {
      final minSigma = const ConfigGlassmorphism(
        intensidad: ConfigGlassmorphism.intensidadMin,
      ).sigmaBlur;
      final maxSigma = const ConfigGlassmorphism(
        intensidad: ConfigGlassmorphism.intensidadMax,
      ).sigmaBlur;

      expect(minSigma, greaterThanOrEqualTo(2.5));
      expect(maxSigma, lessThanOrEqualTo(8.0));
    });
  });

  group('SuperficieGlass', () {
    testWidgets(
      'por defecto usa cristal fluido sin BackdropFilter y solo activa blur GPU bajo opt-in',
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

        // Por defecto: 0 BackdropFilter (máxima fluidez 144 Hz)
        expect(find.byType(BackdropFilter), findsNothing);

        // Al activar desenfoqueRealGpu: monta BackdropFilter en la barra
        ServicioPreferencias.configGlassmorphismNotifier.value =
            const ConfigGlassmorphism(activo: true, desenfoqueRealGpu: true);
        await tester.pump();
        expect(find.byType(BackdropFilter), findsOneWidget);

        // Al desactivar Glassmorphism: lo omite de inmediato
        ServicioPreferencias.configGlassmorphismNotifier.value =
            const ConfigGlassmorphism(activo: false, desenfoqueRealGpu: true);
        await tester.pump();
        expect(find.byType(BackdropFilter), findsNothing);
      },
    );

    testWidgets(
      'botones del reproductor nunca montan BackdropFilter ni con desenfoqueRealGpu activo',
      (tester) async {
        ServicioPreferencias.configGlassmorphismNotifier.value =
            const ConfigGlassmorphism(
              activo: true,
              aplicarEnBotonesReproductor: true,
              desenfoqueRealGpu: true,
            );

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

        expect(find.byType(BackdropFilter), findsNothing);
        final decoracionActiva = tester
            .widget<DecoratedBox>(find.byType(DecoratedBox).first)
            .decoration as BoxDecoration;
        expect(decoracionActiva.gradient, isNotNull);

        ServicioPreferencias.configGlassmorphismNotifier.value =
            const ConfigGlassmorphism(
              activo: true,
              aplicarEnBotonesReproductor: false,
              desenfoqueRealGpu: true,
            );
        await tester.pump();
        final decoracionRespaldo = tester
            .widget<DecoratedBox>(find.byType(DecoratedBox).first)
            .decoration as BoxDecoration;
        expect(decoracionRespaldo.gradient, isNull);
        expect(decoracionRespaldo.color, Colors.transparent);
      },
    );

    testWidgets(
      'soporta borde superior personalizado con ClipRect cuando desenfoqueRealGpu está activo',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SuperficieGlass(
                configOverride: ConfigGlassmorphism(
                  activo: true,
                  desenfoqueRealGpu: true,
                ),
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
      },
    );
  });

  group('ModalGlassmorphism', () {
    testWidgets(
      'permite alternar maestro, botones, blur GPU y elegir preset',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: ModalGlassmorphism())),
        );

        expect(find.text('Glassmorphism UI'), findsOneWidget);
        expect(find.text('Activar efecto Glassmorphism'), findsOneWidget);
        expect(find.text('En botones del reproductor'), findsOneWidget);
        expect(find.text('Desenfoque real (GPU)'), findsOneWidget);

        // Seleccionar preset Cristal · 80%
        await tester.ensureVisible(find.text('Cristal · 80%'));
        await tester.tap(find.text('Cristal · 80%'));
        await tester.pump();
        expect(
          ServicioPreferencias.configGlassmorphismNotifier.value.porcentaje,
          80,
        );

        // Activar Desenfoque real (GPU)
        await tester.ensureVisible(find.text('Desenfoque real (GPU)'));
        await tester.tap(find.text('Desenfoque real (GPU)'));
        await tester.pump();
        expect(
          ServicioPreferencias
              .configGlassmorphismNotifier
              .value
              .desenfoqueRealGpu,
          isTrue,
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
      },
    );
  });
}
