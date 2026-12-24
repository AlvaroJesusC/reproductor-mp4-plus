import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/constantes/temas_app.dart';
import 'package:reproductormp4/modelos/modelo_config_glassmorphism.dart';
import 'package:reproductormp4/modelos/modelo_opciones_reproduccion.dart';
import 'package:reproductormp4/pantallas/pestanas/pestana_ajustes.dart';
import 'package:reproductormp4/servicios/servicio_preferencias.dart';
import 'package:reproductormp4/widgets/reproductor/controles_reproductor.dart';
import 'package:reproductormp4/widgets/reproductor/panel_lateral_opciones.dart';
import 'package:reproductormp4/widgets/superficie_glass.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ServicioPreferencias.reiniciarInstanciaParaPruebas();
  });

  group('EstiloControlesReproductor persistencia', () {
    test('usa estandar por defecto y persiste minimalista y lateral', () async {
      final inicial =
          await ServicioPreferencias.obtenerEstiloControlesReproductor();
      expect(inicial, EstiloControlesReproductor.estandar);
      expect(
        ServicioPreferencias.estiloControlesReproductorNotifier.value,
        EstiloControlesReproductor.estandar,
      );

      await ServicioPreferencias.guardarEstiloControlesReproductor(
        EstiloControlesReproductor.minimalistaLateral,
      );
      expect(
        ServicioPreferencias.estiloControlesReproductorNotifier.value,
        EstiloControlesReproductor.minimalistaLateral,
      );

      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      await ServicioPreferencias.cargarPreferenciasAvanzadas();
      expect(
        ServicioPreferencias.estiloControlesReproductorNotifier.value,
        EstiloControlesReproductor.minimalistaLateral,
      );

      await ServicioPreferencias.guardarEstiloControlesReproductor(
        EstiloControlesReproductor.minimalista,
      );
      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      final recuperado =
          await ServicioPreferencias.obtenerEstiloControlesReproductor();
      expect(recuperado, EstiloControlesReproductor.minimalista);
    });
  });

  group('PestanaAjustes selector de estilo de controles', () {
    testWidgets('permite elegir entre Estándar, Minimalista y Lateral', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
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
        find.text('Estilo de controles del reproductor'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Estándar'), findsOneWidget);
      expect(find.text('Minimalista'), findsOneWidget);
      expect(find.text('Lateral'), findsOneWidget);

      await tester.tap(find.text('Minimalista'));
      await tester.pumpAndSettle();
      expect(
        ServicioPreferencias.estiloControlesReproductorNotifier.value,
        EstiloControlesReproductor.minimalista,
      );
      expect(
        find.text(EstiloControlesReproductor.minimalista.descripcion),
        findsOneWidget,
      );

      await tester.tap(find.text('Lateral'));
      await tester.pumpAndSettle();
      expect(
        ServicioPreferencias.estiloControlesReproductorNotifier.value,
        EstiloControlesReproductor.minimalistaLateral,
      );

      await tester.tap(find.text('Estándar'));
      await tester.pumpAndSettle();
      expect(
        ServicioPreferencias.estiloControlesReproductorNotifier.value,
        EstiloControlesReproductor.estandar,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('ControlesReproductor en modos Minimalista y Lateral', () {
    Widget construirReproductor({
      required ValueNotifier<EstadoProgresoReproductor> estadoProgreso,
      required ValueNotifier<EstadoReproduccionVideo> estadoReproduccion,
      required bool esHorizontal,
      VoidCallback? alMostrarPistas,
      VoidCallback? alMostrarPlaylist,
      VoidCallback? alAlternarBloqueo,
      VoidCallback? alMostrarAspecto,
      VoidCallback? alAlternarFavorito,
      VoidCallback? alCapturar,
      VoidCallback? alTemporizador,
      VoidCallback? alMinimizar,
      VoidCallback? alSiguiente,
    }) {
      return MaterialApp(
        theme: TemasApp.temaOscuroCine,
        home: Scaffold(
          backgroundColor: Colors.black,
          body: ControlesReproductor(
            tituloVideo: 'Película Cinemática 4K',
            estadoProgreso: estadoProgreso,
            estadoReproduccion: estadoReproduccion,
            pantallaBloqueada: false,
            velocidadActual: 1.5,
            aspectoActual: ModoRelacionAspecto.ajustar,
            esPantallaCompletaHorizontal: esHorizontal,
            cantidadVideosPlaylist: 5,
            hayAnterior: true,
            haySiguiente: true,
            alAlternarPlayPause: () {},
            alCambiarProgreso: (_) {},
            alFinalizarCambioProgreso: (_) {},
            alRegresar: () {},
            alAlternarBloqueo: alAlternarBloqueo ?? () {},
            alMostrarModalVelocidad: () {},
            alMostrarModalAspecto: alMostrarAspecto ?? () {},
            alMostrarModalPistas: alMostrarPistas ?? () {},
            alAlternarOrientacion: () {},
            alSaltarAdelante: () {},
            alSaltarAtras: () {},
            alVideoAnterior: () {},
            alSiguienteVideo: alSiguiente ?? () {},
            alCapturarPantalla: alCapturar ?? () {},
            alMostrarPlaylist: alMostrarPlaylist ?? () {},
            alMostrarTemporizadorApagado: alTemporizador ?? () {},
            alAlternarFavorito: alAlternarFavorito ?? () {},
            alMinimizar: alMinimizar ?? () {},
          ),
        ),
      );
    }

    testWidgets(
      'modo Minimalista limpia el HUD y organiza PanelLateralOpciones en pestañas Rápido y Más',
      (tester) async {
        tester.view.physicalSize = const Size(840, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final estadoProgreso = ValueNotifier(
          const EstadoProgresoReproductor(posicionMs: 45000, duracionMs: 180000),
        );
        final estadoReproduccion = ValueNotifier(
          const EstadoReproduccionVideo(reproduciendo: true),
        );
        addTearDown(() {
          estadoProgreso.dispose();
          estadoReproduccion.dispose();
        });

        var abrioPistas = false;
        var abrioPlaylist = false;
        var bloqueoActivado = false;
        var favoritoPulsado = false;
        var siguientePulsado = false;

        await ServicioPreferencias.guardarEstiloControlesReproductor(
          EstiloControlesReproductor.minimalista,
        );

        await tester.pumpWidget(
          construirReproductor(
            estadoProgreso: estadoProgreso,
            estadoReproduccion: estadoReproduccion,
            esHorizontal: true,
            alMostrarPistas: () => abrioPistas = true,
            alMostrarPlaylist: () => abrioPlaylist = true,
            alAlternarBloqueo: () => bloqueoActivado = true,
            alAlternarFavorito: () => favoritoPulsado = true,
            alSiguiente: () => siguientePulsado = true,
          ),
        );
        await tester.pump();

        // Controles esenciales visibles
        expect(find.text('Película Cinemática 4K'), findsOneWidget);
        expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
        expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
        expect(find.byIcon(Icons.more_horiz_rounded), findsOneWidget);
        expect(find.byIcon(Icons.fullscreen_exit_rounded), findsOneWidget);

        // Elementos secundarios retirados del HUD principal
        expect(find.byIcon(Icons.replay_10_rounded), findsNothing);
        expect(find.byIcon(Icons.forward_10_rounded), findsNothing);
        expect(find.byIcon(Icons.star_outline_rounded), findsNothing);
        expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
        expect(find.byIcon(Icons.bedtime_outlined), findsNothing);
        expect(find.byIcon(Icons.subtitles_outlined), findsNothing);
        expect(find.byIcon(Icons.playlist_play_rounded), findsNothing);
        expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
        expect(find.byIcon(Icons.aspect_ratio_rounded), findsNothing);
        expect(find.text('1.5x'), findsNothing);

        // Abrir el panel lateral: muestra las 2 pestañas limpias (Rápido / Más)
        await tester.tap(find.byIcon(Icons.more_horiz_rounded));
        await tester.pumpAndSettle();

        expect(find.byType(PanelLateralOpciones), findsOneWidget);
        expect(find.text('Rápido'), findsOneWidget);
        expect(find.text('Más'), findsOneWidget);

        // Pestaña Rápido: tira limpia de solo iconos + filas esenciales sin scroll
        expect(find.byTooltip('Bloquear pantalla'), findsOneWidget);
        expect(find.byTooltip('Favorito'), findsOneWidget);
        expect(find.byTooltip('Capturar fotograma HD'), findsOneWidget);
        expect(find.byTooltip('Temporizador de apagado'), findsOneWidget);
        expect(find.byTooltip('Minimizar reproductor'), findsOneWidget);
        expect(find.text('Subtítulos y Audio'), findsOneWidget);
        expect(find.text('Lista de videos'), findsOneWidget);
        expect(find.text('Ajuste de pantalla'), findsOneWidget);
        expect(find.byTooltip('Video anterior'), findsOneWidget);
        expect(find.byTooltip('Siguiente video'), findsOneWidget);

        // Favorito alterna en vivo sin cerrar el panel
        await tester.tap(find.byTooltip('Favorito'));
        await tester.pump();
        expect(favoritoPulsado, isTrue);

        // Cambiar a la pestaña Más muestra las herramientas secundarias y el estilo
        await tester.tap(find.text('Más'));
        await tester.pumpAndSettle();
        expect(find.text('Estilo de controles'), findsOneWidget);
        expect(find.text('Fijar en vertical'), findsOneWidget);

        // Volver a Rápido y probar Subtítulos y Audio
        await tester.tap(find.text('Rápido'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Subtítulos y Audio'));
        await tester.pumpAndSettle();
        expect(abrioPistas, isTrue);

        // Reabrir y probar Bloquear desde la tira limpia de iconos
        await tester.tap(find.byIcon(Icons.more_horiz_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Bloquear pantalla'));
        await tester.pumpAndSettle();
        expect(bloqueoActivado, isTrue);

        // Reabrir y probar Siguiente video integrado junto a Lista de videos
        await tester.tap(find.byIcon(Icons.more_horiz_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Siguiente video'));
        await tester.pumpAndSettle();
        expect(siguientePulsado, isTrue);

        // Reabrir y probar abrir Lista de videos
        await tester.tap(find.byIcon(Icons.more_horiz_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lista de videos'));
        await tester.pumpAndSettle();
        expect(abrioPlaylist, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'modo Minimalista Lateral muestra riel lateral sin overflow y vuelve a Estándar en vivo',
      (tester) async {
        tester.view.physicalSize = const Size(640, 320);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final estadoProgreso = ValueNotifier(
          const EstadoProgresoReproductor(posicionMs: 20000, duracionMs: 120000),
        );
        final estadoReproduccion = ValueNotifier(
          const EstadoReproduccionVideo(reproduciendo: false),
        );
        addTearDown(() {
          estadoProgreso.dispose();
          estadoReproduccion.dispose();
        });

        var bloqueoActivado = false;
        var pistasAbiertas = false;

        await ServicioPreferencias.guardarEstiloControlesReproductor(
          EstiloControlesReproductor.minimalistaLateral,
        );

        await tester.pumpWidget(
          construirReproductor(
            estadoProgreso: estadoProgreso,
            estadoReproduccion: estadoReproduccion,
            esHorizontal: true,
            alAlternarBloqueo: () => bloqueoActivado = true,
            alMostrarPistas: () => pistasAbiertas = true,
          ),
        );
        await tester.pump();

        // El riel lateral incluye subtítulos, bloqueo, orientación y más opciones en el borde derecho
        final rectBloqueo = tester.getRect(
          find.byIcon(Icons.lock_outline_rounded),
        );
        expect(rectBloqueo.right, greaterThan(575.0));

        await tester.tap(find.byIcon(Icons.lock_outline_rounded));
        await tester.tap(find.byIcon(Icons.subtitles_outlined));
        await tester.pump();
        expect(bloqueoActivado, isTrue);
        expect(pistasAbiertas, isTrue);

        // También sin overflow en vertical angosto
        tester.view.physicalSize = const Size(360, 740);
        await tester.pumpWidget(
          construirReproductor(
            estadoProgreso: estadoProgreso,
            estadoReproduccion: estadoReproduccion,
            esHorizontal: false,
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        // Volver a Estándar restaura los botones centrales y la botonera inferior al instante
        await ServicioPreferencias.guardarEstiloControlesReproductor(
          EstiloControlesReproductor.estandar,
        );
        await tester.pump();
        expect(find.byIcon(Icons.replay_10_rounded), findsOneWidget);
        expect(find.byIcon(Icons.forward_10_rounded), findsOneWidget);
        expect(find.byIcon(Icons.playlist_play_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Minimalista y Lateral aplican botones Glassmorphism con esquinas redondeadas y cero BackdropFilter',
      (tester) async {
        tester.view.physicalSize = const Size(840, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final estadoProgreso = ValueNotifier(
          const EstadoProgresoReproductor(posicionMs: 15000, duracionMs: 120000),
        );
        final estadoReproduccion = ValueNotifier(
          const EstadoReproduccionVideo(reproduciendo: true),
        );
        addTearDown(() {
          estadoProgreso.dispose();
          estadoReproduccion.dispose();
        });

        await ServicioPreferencias.guardarConfigGlassmorphism(
          const ConfigGlassmorphism(
            activo: true,
            aplicarEnBotonesReproductor: true,
            desenfoqueRealGpu: true,
            intensidad: 0.70,
          ),
        );

        // 1. Modo Minimalista: Regresar, Más opciones y Pantalla completa usan SuperficieGlass redondeada
        await ServicioPreferencias.guardarEstiloControlesReproductor(
          EstiloControlesReproductor.minimalista,
        );
        await tester.pumpWidget(
          construirReproductor(
            estadoProgreso: estadoProgreso,
            estadoReproduccion: estadoReproduccion,
            esHorizontal: true,
          ),
        );
        await tester.pump();

        expect(find.byType(BackdropFilter), findsNothing);
        final glassMinimalista = tester
            .widgetList<SuperficieGlass>(find.byType(SuperficieGlass))
            .where((g) => !g.esCircular && g.borderRadius != null)
            .toList();
        expect(glassMinimalista.length, greaterThanOrEqualTo(3));

        // 2. Modo Lateral: Regresar + 4 botones laterales individuales con esquinas redondeadas
        await ServicioPreferencias.guardarEstiloControlesReproductor(
          EstiloControlesReproductor.minimalistaLateral,
        );
        await tester.pump();

        expect(find.byType(BackdropFilter), findsNothing);
        final glassLateral = tester
            .widgetList<SuperficieGlass>(find.byType(SuperficieGlass))
            .where((g) => !g.esCircular && g.borderRadius != null)
            .toList();
        expect(glassLateral.length, greaterThanOrEqualTo(5));

        // 3. Desactivar Glassmorphism en botones quita el gradiente de cristal al instante
        await ServicioPreferencias.guardarConfigGlassmorphism(
          const ConfigGlassmorphism(
            activo: true,
            aplicarEnBotonesReproductor: false,
            intensidad: 0.70,
          ),
        );
        await tester.pump();

        final botonBackGlass = find.ancestor(
          of: find.byIcon(Icons.arrow_back_rounded),
          matching: find.byType(SuperficieGlass),
        );
        final decoRespaldo = tester
            .widget<DecoratedBox>(
              find.descendant(
                of: botonBackGlass,
                matching: find.byType(DecoratedBox),
              ).first,
            )
            .decoration as BoxDecoration;
        expect(decoRespaldo.gradient, isNull);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
