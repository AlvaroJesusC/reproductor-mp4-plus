import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/modelos/modelo_config_boton_desbloqueo.dart';
import 'package:reproductormp4/modelos/modelo_config_glassmorphism.dart';
import 'package:reproductormp4/modelos/modelo_paleta_acento.dart';
import 'package:reproductormp4/pantallas/pestanas/pestana_ajustes.dart';
import 'package:reproductormp4/servicios/servicio_preferencias.dart';
import 'package:reproductormp4/widgets/modal_boton_desbloqueo.dart';
import 'package:reproductormp4/widgets/reproductor/boton_desbloqueo_flotante.dart';
import 'package:reproductormp4/widgets/superficie_glass.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ServicioPreferencias.reiniciarInstanciaParaPruebas();
  });

  group('ConfigBotonDesbloqueo', () {
    test('normaliza valores fuera de rango, no finitos y al paso de 0.05', () {
      const bajo = ConfigBotonDesbloqueo(escala: 0.10);
      const alto = ConfigBotonDesbloqueo(escala: 4.0);
      const nan = ConfigBotonDesbloqueo(escala: double.nan);
      const inf = ConfigBotonDesbloqueo(escala: double.infinity);
      const intermedio = ConfigBotonDesbloqueo(escala: 1.13);

      expect(bajo.normalizar().escala, ConfigBotonDesbloqueo.escalaMin);
      expect(alto.normalizar().escala, ConfigBotonDesbloqueo.escalaMax);
      expect(nan.normalizar().escala, ConfigBotonDesbloqueo.escalaPorDefecto);
      expect(inf.normalizar().escala, ConfigBotonDesbloqueo.escalaPorDefecto);
      expect(intermedio.normalizar().escala, closeTo(1.15, 0.001));
    });

    test('serializa y deserializa JSON preservando posicion, escala y estilo', () {
      const original = ConfigBotonDesbloqueo(
        posicion: PosicionBotonDesbloqueo.arribaDerecha,
        escala: 1.25,
        estilo: EstiloBotonDesbloqueo.compacto,
      );

      final restaurado = ConfigBotonDesbloqueo.desdeJson(original.aJson());
      expect(restaurado, original);
      expect(restaurado.porcentajeTamano, 125);
      expect(restaurado.etiquetaTamano, 'Grande');

      // JSON corrupto cae a porDefecto sin lanzar excepciones
      expect(
        ConfigBotonDesbloqueo.desdeJson('{invalido'),
        ConfigBotonDesbloqueo.porDefecto,
      );
    });

    test('identifica presets predefinidos y persiste en ServicioPreferencias', () async {
      expect(ConfigBotonDesbloqueo.presets.length, greaterThanOrEqualTo(4));
      expect(
        ConfigBotonDesbloqueo.porDefecto.presetCoincidente?.id,
        'clasico',
      );

      final presetDiscreto = ConfigBotonDesbloqueo.presets.firstWhere(
        (p) => p.id == 'discreto',
      );
      await ServicioPreferencias.guardarConfigBotonDesbloqueo(
        presetDiscreto.config,
      );
      expect(
        ServicioPreferencias.configBotonDesbloqueoNotifier.value,
        presetDiscreto.config,
      );

      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      final recuperada =
          await ServicioPreferencias.obtenerConfigBotonDesbloqueo();
      expect(recuperada, presetDiscreto.config);
      expect(
        ServicioPreferencias.configBotonDesbloqueoNotifier.value,
        presetDiscreto.config,
      );
    });
  });

  group('BotonDesbloqueoFlotante y CapaBotonDesbloqueoFlotante', () {
    testWidgets(
      'usa SuperficieGlass 144Hz sin BackdropFilter y sincroniza el borde con el color de acento',
      (tester) async {
        var desbloqueos = 0;

        await ServicioPreferencias.guardarPaletaAcento(
          PaletaAcentoApp.azulElectrico,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: BotonDesbloqueoFlotante(
                  config: ConfigBotonDesbloqueo.porDefecto,
                  alDesbloquear: () => desbloqueos++,
                ),
              ),
            ),
          ),
        );

        expect(find.text('Desbloquear'), findsOneWidget);
        expect(find.byType(SuperficieGlass), findsOneWidget);
        // Cero BackdropFilter sobre el video para mantener 144 Hz sin lag
        expect(find.byType(BackdropFilter), findsNothing);

        final glassAzul = tester.widget<SuperficieGlass>(
          find.byType(SuperficieGlass),
        );
        expect(glassAzul.esBotonReproductor, isTrue);
        expect(
          glassAzul.colorBorde!.toARGB32() & 0x00FFFFFF,
          PaletaAcentoApp.azulElectrico.acentoPrimario.toARGB32() & 0x00FFFFFF,
        );

        // Cambiar color de acento en vivo a Violeta Nocturno y verificar el borde
        await ServicioPreferencias.guardarPaletaAcento(
          PaletaAcentoApp.violetaNocturno,
        );
        await tester.pump();

        final glassVioleta = tester.widget<SuperficieGlass>(
          find.byType(SuperficieGlass),
        );
        expect(
          glassVioleta.colorBorde!.toARGB32() & 0x00FFFFFF,
          PaletaAcentoApp.violetaNocturno.acentoPrimario.toARGB32() &
              0x00FFFFFF,
        );

        await tester.tap(find.text('Desbloquear'));
        await tester.pump();
        expect(desbloqueos, 1);
      },
    );

    testWidgets(
      'escala el tamano y soporta estilo compacto solo icono + posiciones perimetrales',
      (tester) async {
        tester.view.physicalSize = const Size(800, 400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        const pequeno = ConfigBotonDesbloqueo(
          posicion: PosicionBotonDesbloqueo.arribaDerecha,
          escala: 0.80,
          estilo: EstiloBotonDesbloqueo.capsula,
        );
        await ServicioPreferencias.guardarConfigBotonDesbloqueo(pequeno);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  CapaBotonDesbloqueoFlotante(
                    visible: true,
                    alDesbloquear: () {},
                  ),
                ],
              ),
            ),
          ),
        );

        final rectPequeno = tester.getRect(find.byType(BotonDesbloqueoFlotante));
        // En esquina superior derecha
        expect(rectPequeno.right, greaterThan(600));
        expect(rectPequeno.top, lessThan(80));

        // Aumentar escala y mover a esquina inferior izquierda
        const grande = ConfigBotonDesbloqueo(
          posicion: PosicionBotonDesbloqueo.abajoIzquierda,
          escala: 1.40,
          estilo: EstiloBotonDesbloqueo.capsula,
        );
        await ServicioPreferencias.guardarConfigBotonDesbloqueo(grande);
        await tester.pumpAndSettle();

        final rectGrande = tester.getRect(find.byType(BotonDesbloqueoFlotante));
        expect(rectGrande.width, greaterThan(rectPequeno.width));
        expect(rectGrande.left, lessThan(100));
        expect(rectGrande.bottom, greaterThan(300));

        // Cambiar a estilo compacto (solo icono)
        const compacto = ConfigBotonDesbloqueo(
          posicion: PosicionBotonDesbloqueo.centroDerecha,
          escala: 1.00,
          estilo: EstiloBotonDesbloqueo.compacto,
        );
        await ServicioPreferencias.guardarConfigBotonDesbloqueo(compacto);
        await tester.pumpAndSettle();

        expect(find.text('Desbloquear'), findsNothing);
        expect(find.byIcon(Icons.lock_rounded), findsOneWidget);

        // Respeta fallback sin degradado cuando Glassmorphism en botones esta desactivado
        ServicioPreferencias.configGlassmorphismNotifier.value =
            const ConfigGlassmorphism(
              activo: true,
              aplicarEnBotonesReproductor: false,
            );
        await tester.pump();
        final glassSinEfecto = tester.widget<SuperficieGlass>(
          find.byType(SuperficieGlass),
        );
        expect(
          glassSinEfecto.colorBorde!.toARGB32() & 0x00FFFFFF,
          PaletaAcentoApp.porDefecto.acentoPrimario.toARGB32() & 0x00FFFFFF,
        );
      },
    );
  });

  group('ModalBotonDesbloqueo', () {
    testWidgets(
      'permite elegir presets, estilo, tamano, posicion y restablecer sin overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => ModalBotonDesbloqueo.mostrar(context),
                  child: const Text('Configurar'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Configurar'));
        await tester.pumpAndSettle();

        expect(find.text('Botón de desbloqueo'), findsOneWidget);
        expect(find.text('Ajustes predefinidos'), findsOneWidget);

        // Elegir preset "Discreto" (arriba izq., 85%, solo icono)
        await tester.tap(find.text('Discreto'));
        await tester.pumpAndSettle();
        expect(
          ServicioPreferencias.configBotonDesbloqueoNotifier.value.posicion,
          PosicionBotonDesbloqueo.arribaIzquierda,
        );
        expect(
          ServicioPreferencias
              .configBotonDesbloqueoNotifier
              .value
              .porcentajeTamano,
          85,
        );
        expect(
          ServicioPreferencias.configBotonDesbloqueoNotifier.value.estilo,
          EstiloBotonDesbloqueo.compacto,
        );

        // Cambiar a estilo "Con texto" y tamaño "Grande · 120%"
        await tester.ensureVisible(find.text('Con texto'));
        await tester.tap(find.text('Con texto'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Grande · 120%'));
        await tester.tap(find.text('Grande · 120%'));
        await tester.pumpAndSettle();

        expect(
          ServicioPreferencias.configBotonDesbloqueoNotifier.value.estilo,
          EstiloBotonDesbloqueo.capsula,
        );
        expect(
          ServicioPreferencias
              .configBotonDesbloqueoNotifier
              .value
              .porcentajeTamano,
          120,
        );

        // Elegir posición "Abj. der." en el selector perimetral
        await tester.ensureVisible(find.text('Abj. der.'));
        await tester.tap(find.text('Abj. der.'));
        await tester.pumpAndSettle();
        expect(
          ServicioPreferencias.configBotonDesbloqueoNotifier.value.posicion,
          PosicionBotonDesbloqueo.abajoDerecha,
        );

        // Restablecer vuelve a porDefecto
        await tester.tap(find.text('Restablecer'));
        await tester.pumpAndSettle();
        expect(
          ServicioPreferencias.configBotonDesbloqueoNotifier.value,
          ConfigBotonDesbloqueo.porDefecto,
        );

        // Aplicar preset "Pulgar der." y cerrar con Listo
        await tester.ensureVisible(find.text('Pulgar der.'));
        await tester.tap(find.text('Pulgar der.'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Listo'));
        await tester.pumpAndSettle();

        expect(find.byType(ModalBotonDesbloqueo), findsNothing);
        expect(
          ServicioPreferencias.configBotonDesbloqueoNotifier.value.posicion,
          PosicionBotonDesbloqueo.abajoDerecha,
        );
        expect(
          ServicioPreferencias
              .configBotonDesbloqueoNotifier
              .value
              .porcentajeTamano,
          115,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'se abre desde PestanaAjustes y no produce overflow en modo horizontal',
      (tester) async {
        tester.view.physicalSize = const Size(800, 360);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PestanaAjustes(
                alElegirOrdenPredeterminado: () {},
                alCalibrarOpacidadPaneles: () {},
                alBuscarActualizaciones: () {},
              ),
            ),
          ),
        );

        await tester.scrollUntilVisible(
          find.text('Botón de desbloqueo'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(find.text('Botón de desbloqueo'), findsOneWidget);
        await tester.tap(find.text('Botón de desbloqueo'));
        await tester.pumpAndSettle();

        expect(find.byType(ModalBotonDesbloqueo), findsOneWidget);
        expect(find.text('Ajustes predefinidos'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
