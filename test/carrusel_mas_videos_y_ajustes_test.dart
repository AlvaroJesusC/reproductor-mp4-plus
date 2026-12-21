import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/constantes/temas_app.dart';
import 'package:reproductormp4/modelos/modelo_opciones_reproduccion.dart';
import 'package:reproductormp4/modelos/modelo_orden_videos.dart';
import 'package:reproductormp4/modelos/modelo_video.dart';
import 'package:reproductormp4/pantallas/pestanas/pestana_ajustes.dart';
import 'package:reproductormp4/servicios/servicio_preferencias.dart';
import 'package:reproductormp4/widgets/reproductor/carrusel_mas_videos_reproductor.dart';
import 'package:reproductormp4/widgets/reproductor/controles_reproductor.dart';
import 'package:shared_preferences/shared_preferences.dart';

ModeloVideo _crearVideoPrueba(
  int indice, {
  int duracionMs = 120000,
  int posicionMs = 0,
  bool completado = false,
}) {
  return ModeloVideo(
    id: 'video_$indice',
    ruta: '/storage/emulated/0/Movies/video_$indice.mp4',
    nombre: 'Episodio $indice.mp4',
    nombreSinExtension: 'Episodio $indice',
    carpetaContenedora: '/storage/emulated/0/Movies',
    extension: 'mp4',
    tamanoBytes: 1024 * 1024 * 25,
    fechaModificacion: DateTime(2026, 1, indice.clamp(1, 28)),
    duracionTotalMs: duracionMs,
    posicionGuardadaMs: posicionMs,
    estaCompletado: completado,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ServicioPreferencias.reiniciarInstanciaParaPruebas();
  });

  group('ServicioPreferencias carrusel Más videos', () {
    test('está desactivado por defecto y persiste los cambios', () async {
      final inicial = await ServicioPreferencias.obtenerCarruselMasVideos();
      expect(inicial, isFalse);
      expect(ServicioPreferencias.carruselMasVideosNotifier.value, isFalse);

      await ServicioPreferencias.guardarCarruselMasVideos(true);
      expect(ServicioPreferencias.carruselMasVideosNotifier.value, isTrue);

      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      final recuperado = await ServicioPreferencias.obtenerCarruselMasVideos();
      expect(recuperado, isTrue);
      expect(ServicioPreferencias.carruselMasVideosNotifier.value, isTrue);
    });
  });

  group('PestanaAjustes', () {
    testWidgets(
      'muestra todos los ajustes movidos del menú y permite activar el carrusel',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        var ordenPulsado = false;
        var opacidadPulsada = false;
        var actualizarPulsado = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: TemasApp.temaOscuroCine,
            home: Scaffold(
              body: PestanaAjustes(
                alElegirOrdenPredeterminado: () => ordenPulsado = true,
                alCalibrarOpacidadPaneles: () => opacidadPulsada = true,
                alBuscarActualizaciones: () => actualizarPulsado = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final listaScrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Carrusel "Más videos"'),
          240,
          scrollable: listaScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('Carrusel "Más videos"'), findsOneWidget);

        // Activar el interruptor del carrusel
        expect(ServicioPreferencias.carruselMasVideosNotifier.value, isFalse);
        await tester.tap(find.text('Carrusel "Más videos"'));
        await tester.pumpAndSettle();
        expect(ServicioPreferencias.carruselMasVideosNotifier.value, isTrue);

        // Probar cada acción trasladada desde los 3 puntos
        await tester.scrollUntilVisible(
          find.text('Opacidad de paneles'),
          240,
          scrollable: listaScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('65%'), findsOneWidget);
        await tester.tap(find.text('Opacidad de paneles'));
        await tester.pump();
        expect(opacidadPulsada, isTrue);

        await tester.scrollUntilVisible(
          find.text('Orden predeterminado'),
          240,
          scrollable: listaScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text(CriterioOrdenVideos.nombreAsc.etiqueta), findsOneWidget);
        await tester.tap(find.text('Orden predeterminado'));
        await tester.pump();
        expect(ordenPulsado, isTrue);

        await tester.scrollUntilVisible(
          find.text('Buscar actualizaciones'),
          240,
          scrollable: listaScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Buscar actualizaciones'));
        await tester.pump();
        expect(actualizarPulsado, isTrue);

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ControlesReproductor botón Lista de videos / Carrusel', () {
    Widget construirControles({
      required VoidCallback alMostrarPlaylist,
      required bool esHorizontal,
    }) {
      return MaterialApp(
        theme: TemasApp.temaOscuroCine,
        home: Scaffold(
          backgroundColor: Colors.black,
          body: ControlesReproductor(
            tituloVideo: 'Video de prueba',
            estadoProgreso: ValueNotifier(
              const EstadoProgresoReproductor(
                posicionMs: 30000,
                duracionMs: 120000,
              ),
            ),
            estadoReproduccion: ValueNotifier(const EstadoReproduccionVideo()),
            pantallaBloqueada: false,
            velocidadActual: 1.0,
            aspectoActual: ModoRelacionAspecto.ajustar,
            esPantallaCompletaHorizontal: esHorizontal,
            cantidadVideosPlaylist: 4,
            alAlternarPlayPause: () {},
            alCambiarProgreso: (_) {},
            alFinalizarCambioProgreso: (_) {},
            alRegresar: () {},
            alAlternarBloqueo: () {},
            alMostrarModalVelocidad: () {},
            alMostrarModalAspecto: () {},
            alMostrarModalPistas: () {},
            alAlternarOrientacion: () {},
            alSaltarAdelante: () {},
            alSaltarAtras: () {},
            alMostrarPlaylist: alMostrarPlaylist,
          ),
        ),
      );
    }

    testWidgets(
      'el botón de lista de videos funciona sin añadir filas extra ni overflow en horizontal y vertical',
      (tester) async {
        tester.view.physicalSize = const Size(640, 360);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        var abrioListaOCarrusel = false;
        await ServicioPreferencias.guardarCarruselMasVideos(true);
        await tester.pumpWidget(
          construirControles(
            alMostrarPlaylist: () => abrioListaOCarrusel = true,
            esHorizontal: true,
          ),
        );

        await tester.tap(find.byIcon(Icons.playlist_play_rounded));
        await tester.pump();
        expect(abrioListaOCarrusel, isTrue);
        expect(tester.takeException(), isNull);

        tester.view.physicalSize = const Size(360, 780);
        await tester.pumpWidget(
          construirControles(
            alMostrarPlaylist: () {},
            esHorizontal: false,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.playlist_play_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('CarruselMasVideosReproductor', () {
    testWidgets(
      'renderiza carrusel compacto horizontal, deja espacio libre arriba y selecciona otro video',
      (tester) async {
        tester.view.physicalSize = const Size(640, 360);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final videos = [
          _crearVideoPrueba(1, duracionMs: 185000, posicionMs: 45000),
          _crearVideoPrueba(2, duracionMs: 240000),
          _crearVideoPrueba(3, duracionMs: 310000, completado: true),
        ];

        ModeloVideo? videoSeleccionado;
        int? indiceSeleccionado;

        await tester.pumpWidget(
          MaterialApp(
            theme: TemasApp.temaOscuroCine,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => CarruselMasVideosReproductor.mostrar(
                    context,
                    listaVideos: videos,
                    indiceActual: 0,
                    alSeleccionarVideo: (v, idx) {
                      videoSeleccionado = v;
                      indiceSeleccionado = idx;
                    },
                  ),
                  child: const Text('Abrir carrusel'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir carrusel'));
        await tester.pumpAndSettle();

        expect(find.text('Más videos'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        expect(find.text('Ahora'), findsOneWidget);
        expect(find.text('Episodio 1'), findsOneWidget);
        expect(find.text('Episodio 2'), findsOneWidget);

        // Verificar que sea compacto: ocupa menos de la mitad de la pantalla horizontal (360px)
        final tamanoCarrusel = tester.getSize(
          find.byType(CarruselMasVideosReproductor),
        );
        expect(tamanoCarrusel.height, lessThan(180.0));

        // Seleccionar el segundo video cierra el carrusel e invoca el callback
        await tester.tap(find.text('Episodio 2'));
        await tester.pumpAndSettle();

        expect(find.byType(CarruselMasVideosReproductor), findsNothing);
        expect(videoSeleccionado?.ruta, videos[1].ruta);
        expect(indiceSeleccionado, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'se cierra al deslizar hacia abajo y aplica la opacidad calibrada en vivo',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await ServicioPreferencias.guardarOpacidadPaneles(0.40);
        final videos = [_crearVideoPrueba(1), _crearVideoPrueba(2)];

        await tester.pumpWidget(
          MaterialApp(
            theme: TemasApp.temaOscuroCine,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => CarruselMasVideosReproductor.mostrar(
                    context,
                    listaVideos: videos,
                    indiceActual: 0,
                    alSeleccionarVideo: (_, _) {},
                  ),
                  child: const Text('Abrir carrusel'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir carrusel'));
        await tester.pumpAndSettle();

        final superficie = tester
            .widgetList<DecoratedBox>(
              find.descendant(
                of: find.byType(CarruselMasVideosReproductor),
                matching: find.byType(DecoratedBox),
              ),
            )
            .firstWhere(
              (box) =>
                  box.decoration is BoxDecoration &&
                  (box.decoration as BoxDecoration).borderRadius ==
                      const BorderRadius.vertical(top: Radius.circular(18)),
            );
        final colorAplicado = (superficie.decoration as BoxDecoration).color!;
        expect(colorAplicado.a, closeTo(0.40, 0.02));

        // Deslizar hacia abajo para cerrar
        await tester.fling(
          find.byType(CarruselMasVideosReproductor),
          const Offset(0, 120),
          700,
        );
        await tester.pumpAndSettle();

        expect(find.byType(CarruselMasVideosReproductor), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'permite abrir la lista completa desde el encabezado del carrusel',
      (tester) async {
        tester.view.physicalSize = const Size(640, 360);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        var abrioListaCompleta = false;
        final videos = [_crearVideoPrueba(1), _crearVideoPrueba(2)];

        await tester.pumpWidget(
          MaterialApp(
            theme: TemasApp.temaOscuroCine,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => CarruselMasVideosReproductor.mostrar(
                    context,
                    listaVideos: videos,
                    indiceActual: 0,
                    alSeleccionarVideo: (_, _) {},
                    alAbrirListaCompleta: () => abrioListaCompleta = true,
                  ),
                  child: const Text('Abrir carrusel'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir carrusel'));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.format_list_bulleted_rounded));
        await tester.pumpAndSettle();

        expect(find.byType(CarruselMasVideosReproductor), findsNothing);
        expect(abrioListaCompleta, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
