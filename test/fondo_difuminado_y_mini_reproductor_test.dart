import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/modelos/modelo_config_fondo_difuminado.dart';
import 'package:reproductormp4/modelos/modelo_opciones_reproduccion.dart';
import 'package:reproductormp4/modulos/pip/gestor_pip_global.dart';
import 'package:reproductormp4/modulos/pip/mini_reproductor_flotante.dart';
import 'package:reproductormp4/pantallas/pestanas/pestana_ajustes.dart';
import 'package:reproductormp4/servicios/logica_acople_zoom.dart';
import 'package:reproductormp4/servicios/servicio_preferencias.dart';
import 'package:reproductormp4/widgets/modal_fondo_difuminado.dart';
import 'package:reproductormp4/widgets/reproductor/indicador_gesto_osd.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ServicioPreferencias.reiniciarInstanciaParaPruebas();
    GestorPipGlobal.instancia.tituloVideo.value = 'Ova 4 · Episodio especial muy largo';
    GestorPipGlobal.instancia.estaReproduciendo.value = true;
    GestorPipGlobal.instancia.ratioProgreso.value = 0.35;
  });

  group('ConfigFondoDifuminado y persistencia', () {
    test('normaliza valores extremos, serializa y persiste en preferencias', () async {
      const fueraDeRango = ConfigFondoDifuminado(activo: true, intensidad: 9.0);
      expect(fueraDeRango.normalizar().intensidad, ConfigFondoDifuminado.intensidadMax);

      const nan = ConfigFondoDifuminado(activo: false, intensidad: double.nan);
      expect(nan.normalizar().intensidad, ConfigFondoDifuminado.intensidadPorDefecto);
      expect(nan.resumenCorto, 'Off');

      const personalizado = ConfigFondoDifuminado(activo: true, intensidad: 0.80);
      final restaurado = ConfigFondoDifuminado.desdeJson(personalizado.aJson());
      expect(restaurado, personalizado);
      expect(restaurado.etiquetaNivel, 'Intenso');
      expect(restaurado.sigmaBlur, greaterThan(15.0));

      await ServicioPreferencias.guardarConfigFondoDifuminado(personalizado);
      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      final desdeDisco = await ServicioPreferencias.obtenerConfigFondoDifuminado();
      expect(desdeDisco, personalizado);
      expect(ServicioPreferencias.configFondoDifuminadoNotifier.value, personalizado);
    });
  });

  group('TamanoMiniReproductor y cálculos responsivos', () {
    test('calcula anchos crecientes y seguros incluso en anchos ultra-estrechos', () async {
      for (final ancho in [180.0, 296.0, 366.0, 720.0]) {
        double? previo;
        for (final tamano in TamanoMiniReproductor.values) {
          final anchoVideo = tamano.calcularAnchoVideo(ancho);
          expect(anchoVideo, greaterThan(0));
          expect(anchoVideo, lessThanOrEqualTo(ancho));
          if (previo != null) {
            expect(anchoVideo, greaterThanOrEqualTo(previo));
          }
          previo = anchoVideo;
        }
      }

      await ServicioPreferencias.guardarTamanoMiniReproductor(
        TamanoMiniReproductor.extraGrande,
      );
      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      final cargado = await ServicioPreferencias.obtenerTamanoMiniReproductor();
      expect(cargado, TamanoMiniReproductor.extraGrande);
      expect(
        ServicioPreferencias.tamanoMiniReproductorNotifier.value,
        TamanoMiniReproductor.extraGrande,
      );
    });
  });

  group('LogicaAcopleZoom y acople con fondo difuminado', () {
    test('calcula escala de relleno en horizontal (4:3 y 16:9) y vertical', () {
      // Horizontal 20:9 (800x360) con video 4:3 -> franjas laterales
      final escala43 = LogicaAcopleZoom.calcularEscalaRellenarPantalla(
        tamanoViewport: const Size(800, 360),
        tamanoVideo: const Size(1440, 1080),
        aspecto: ModoRelacionAspecto.ajustar,
      );
      expect(escala43, closeTo((800 / 360) / (4 / 3), 0.01));

      // Vertical 9:20 (360x800) con video 16:9 -> franjas superior/inferior
      final escalaVertical = LogicaAcopleZoom.calcularEscalaRellenarPantalla(
        tamanoViewport: const Size(360, 800),
        tamanoVideo: const Size(1920, 1080),
        aspecto: ModoRelacionAspecto.ajustar,
      );
      expect(escalaVertical, greaterThan(2.0));

      // Modo rellenar ya cubre toda la pantalla
      final escalaRellenar = LogicaAcopleZoom.calcularEscalaRellenarPantalla(
        tamanoViewport: const Size(800, 360),
        tamanoVideo: const Size(1440, 1080),
        aspecto: ModoRelacionAspecto.rellenar,
      );
      expect(escalaRellenar, 1.0);
    });

    test('aplica resistencia elástica bajo 1.0x y acopla suave a Original o Rellenar', () {
      final elastica = LogicaAcopleZoom.aplicarResistenciaElastica(0.60);
      expect(elastica, greaterThanOrEqualTo(LogicaAcopleZoom.escalaMinimaElastica));
      expect(elastica, lessThan(1.0));

      // Soltar tras pellizco elástico hacia abajo -> acople animado a 1.0x
      final acopleBajo = LogicaAcopleZoom.calcularObjetivoAcopleAlSoltar(
        escalaActual: 0.91,
        offsetActual: Offset.zero,
        escalaRellenar: 1.25,
        tamanoViewport: const Size(800, 360),
      );
      expect(acopleBajo.tipo, TipoAcopleZoom.ajusteOriginal);
      expect(acopleBajo.escalaObjetivo, 1.0);
      expect(acopleBajo.debeAnimar, isTrue);

      // Soltar cerca del ajuste exacto a pantalla (1.25x) -> encaje magnético
      final acopleRellenar = LogicaAcopleZoom.calcularObjetivoAcopleAlSoltar(
        escalaActual: 1.20,
        offsetActual: const Offset(6, -4),
        escalaRellenar: 1.25,
        tamanoViewport: const Size(800, 360),
      );
      expect(acopleRellenar.tipo, TipoAcopleZoom.rellenarPantalla);
      expect(acopleRellenar.escalaObjetivo, closeTo(1.25, 0.001));
      expect(acopleRellenar.offsetObjetivo, Offset.zero);
      expect(acopleRellenar.debeAnimar, isTrue);

      // Si el usuario paneó lejos del centro, no se fuerza snap a rellenar
      final paneoLejano = LogicaAcopleZoom.calcularObjetivoAcopleAlSoltar(
        escalaActual: 1.20,
        offsetActual: const Offset(110, 0),
        escalaRellenar: 1.25,
        tamanoViewport: const Size(800, 360),
      );
      expect(paneoLejano.tipo, isNot(TipoAcopleZoom.rellenarPantalla));

      // Zoom libre alto (2.6x) se preserva tal cual
      final zoomLibre = LogicaAcopleZoom.calcularObjetivoAcopleAlSoltar(
        escalaActual: 2.6,
        offsetActual: const Offset(20, -15),
        escalaRellenar: 1.25,
        tamanoViewport: const Size(800, 360),
      );
      expect(zoomLibre.escalaObjetivo, closeTo(2.6, 0.001));
      expect(zoomLibre.tipo, TipoAcopleZoom.ninguno);
    });

    test('acopla opacidad y escala del fondo difuminado al acercar y alejar zoom', () {
      // Con franjas visibles (escalaRellenar = 1.50)
      final enOriginal = LogicaAcopleZoom.calcularEstadoFondoDifuminado(
        escalaActual: 1.0,
        escalaRellenar: 1.50,
      );
      expect(enOriginal.opacidad, 1.0);

      final acercando = LogicaAcopleZoom.calcularEstadoFondoDifuminado(
        escalaActual: 1.44,
        escalaRellenar: 1.50,
      );
      expect(acercando.opacidad, greaterThan(0.0));
      expect(acercando.opacidad, lessThan(1.0));
      expect(acercando.escala, greaterThan(enOriginal.escala));

      final cubierto = LogicaAcopleZoom.calcularEstadoFondoDifuminado(
        escalaActual: 1.70,
        escalaRellenar: 1.50,
      );
      expect(cubierto.opacidad, 0.0);

      // Sin franjas (escalaRellenar = 1.0), pellizco elástico < 1.0 revela desenfoque
      final elastico = LogicaAcopleZoom.calcularEstadoFondoDifuminado(
        escalaActual: 0.90,
        escalaRellenar: 1.0,
      );
      expect(elastico.opacidad, 1.0);
    });
  });

  group('Widgets: MiniReproductorFlotante, Ajustes, ModalFondoDifuminado y OSD', () {
    testWidgets(
      'MiniReproductorFlotante renderiza los 4 tamaños sin desbordamiento en 320px, 390px y 768px',
      (tester) async {
        addTearDown(tester.view.reset);

        for (final ancho in [320.0, 390.0, 768.0]) {
          tester.view.physicalSize = Size(ancho, 800);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: MiniReproductorFlotante(),
                  ),
                ),
              ),
            ),
          );

          for (final tamano in TamanoMiniReproductor.values) {
            ServicioPreferencias.tamanoMiniReproductorNotifier.value = tamano;
            await tester.pumpAndSettle();

            final size = tester.getSize(find.byType(MiniReproductorFlotante));
            expect(size.height, closeTo(tamano.alturaTarjeta, 0.5));
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    testWidgets(
      'PestanaAjustes permite cambiar tamaño del mini-reproductor y abrir ModalFondoDifuminado',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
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
        await tester.pumpAndSettle();

        // Cambiar tamaño del mini-reproductor a XL desde Ajustes
        final listaScrollable = find.byType(Scrollable).first;
        final opcionXl = find.text('XL');
        await tester.scrollUntilVisible(
          opcionXl,
          240,
          scrollable: listaScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(opcionXl);
        await tester.pumpAndSettle();

        expect(
          ServicioPreferencias.tamanoMiniReproductorNotifier.value,
          TamanoMiniReproductor.extraGrande,
        );

        // Abrir modal de Fondo difuminado
        final filaFondo = find.text('Fondo difuminado (Modo Ambiente)');
        await tester.scrollUntilVisible(
          filaFondo,
          -200,
          scrollable: listaScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(filaFondo);
        await tester.pumpAndSettle();

        expect(find.byType(ModalFondoDifuminado), findsOneWidget);
        expect(find.text('Horizontal'), findsOneWidget);
        expect(find.text('Vertical'), findsOneWidget);

        // Elegir preset Cinema (100%)
        await tester.tap(find.text('Cinema · 100%'));
        await tester.pumpAndSettle();
        expect(
          ServicioPreferencias.configFondoDifuminadoNotifier.value.intensidad,
          closeTo(1.0, 0.01),
        );

        // Desactivar con interruptor
        await tester.tap(find.text('Activar fondo difuminado'));
        await tester.pumpAndSettle();
        expect(
          ServicioPreferencias.configFondoDifuminadoNotifier.value.activo,
          isFalse,
        );

        // Cerrar con Listo
        await tester.tap(find.text('Listo'));
        await tester.pumpAndSettle();
        expect(find.byType(ModalFondoDifuminado), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'IndicadorGestoOSD muestra etiqueta de acople a pantalla y ajuste original',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: IndicadorGestoOSD(
                tipoGesto: TipoGestoOSD.zoom,
                porcentajeZoom: 1.34,
                etiquetaZoomEspecial: 'Ajuste a pantalla',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ajuste a pantalla (134%)'), findsOneWidget);
        expect(find.byIcon(Icons.fit_screen_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
