import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/constantes/temas_app.dart';
import 'package:reproductormp4/modelos/modelo_opciones_reproduccion.dart';
import 'package:reproductormp4/pantallas/pestanas/pestana_ajustes.dart';
import 'package:reproductormp4/servicios/servicio_preferencias.dart';
import 'package:reproductormp4/widgets/reproductor/controles_reproductor.dart';
import 'package:reproductormp4/widgets/reproductor/panel_lateral_opciones.dart';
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

      await tester.ensureVisible(
        find.text('Estilo de controles del reproductor'),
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
      'modo Minimalista limpia el HUD y reubica controles en PanelLateralOpciones',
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

        // Abrir el panel lateral y verificar que todas las acciones reubicadas están disponibles
        await tester.tap(find.byIcon(Icons.more_horiz_rounded));
        await tester.pumpAndSettle();

        expect(find.byType(PanelLateralOpciones), findsOneWidget);
        expect(find.text('Bloquear'), findsOneWidget);
        expect(find.text('Favorito'), findsOneWidget);
        expect(find.text('Captura'), findsOneWidget);
        expect(find.text('Timer'), findsOneWidget);
        expect(find.text('Mini'), findsOneWidget);
        expect(find.text('Subtítulos y Audio'), findsOneWidget);
        expect(find.text('Lista de videos / Episodios'), findsOneWidget);
        expect(find.text('Ajuste de pantalla'), findsOneWidget);

        // Favorito funciona en vivo sin cerrar el panel
        await tester.tap(find.text('Favorito'));
        await tester.pump();
        expect(favoritoPulsado, isTrue);

        // Subtítulos cierra panel y ejecuta callback
        await tester.tap(find.text('Subtítulos y Audio'));
        await tester.pumpAndSettle();
        expect(abrioPistas, isTrue);

        // Reabrir y probar Bloquear
        await tester.tap(find.byIcon(Icons.more_horiz_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bloquear'));
        await tester.pumpAndSettle();
        expect(bloqueoActivado, isTrue);

        // Reabrir y probar Lista de videos
        await tester.tap(find.byIcon(Icons.more_horiz_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lista de videos / Episodios'));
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
  });
}
