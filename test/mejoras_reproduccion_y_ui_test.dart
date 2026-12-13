import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reproductormp4/constantes/temas_app.dart';
import 'package:reproductormp4/modelos/modelo_capitulo_video.dart';
import 'package:reproductormp4/modelos/modelo_estilo_subtitulos.dart';
import 'package:reproductormp4/modelos/modelo_opciones_reproduccion.dart';
import 'package:reproductormp4/modelos/modelo_pista_media.dart';
import 'package:reproductormp4/pantallas/pantalla_reproductor.dart';
import 'package:reproductormp4/servicios/servicio_preferencias.dart';
import 'package:reproductormp4/widgets/barra_indice_alfabetico.dart';
import 'package:reproductormp4/widgets/reproductor/capa_subtitulos_estilizados.dart';
import 'package:reproductormp4/widgets/reproductor/controles_reproductor.dart';
import 'package:reproductormp4/widgets/reproductor/modal_pistas_audio_subtitulos.dart';
import 'package:reproductormp4/widgets/reproductor/panel_lateral_opciones.dart';
import 'package:reproductormp4/widgets/reproductor/vista_previa_scrubber.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ServicioPreferencias.reiniciarInstanciaParaPruebas();
  });

  group('EstiloSubtitulos y propiedades mpv', () {
    test('normaliza rangos, serializa JSON y genera propiedades libmpv', () {
      const estilo = EstiloSubtitulos(
        escala: 2.5,
        posicionVertical: 40,
        opacidadFondo: 0.5,
        grosorBorde: 3.0,
        colorTextoHex: '#FFFFD54F',
      );
      final norm = estilo.normalizar();
      expect(norm.escala, EstiloSubtitulos.escalaMax);
      expect(norm.posicionVertical, EstiloSubtitulos.posicionMin);
      expect(norm.opacidadFondo, 0.5);
      expect(norm.grosorBorde, 3.0);
      expect(norm.colorTextoHex, '#FFFFD54F');

      final props = norm.aPropiedadesMpv();
      expect(props['sub-scale'], '1.75');
      expect(props['sub-pos'], '60');
      expect(props['sub-color'], '#FFFFD54F');
      expect(props['sub-back-color'], '#80000000');
      expect(props['sub-border-size'], '3.0');

      final restaurado = EstiloSubtitulos.desdeJson(norm.aJson());
      expect(restaurado, norm);
    });
  });

  group('Persistencia de interruptores de Ajustes', () {
    test('guarda y recupera todos los ajustes activables/desactivables', () async {
      await ServicioPreferencias.guardarEstilizadoSubtitulos(false);
      await ServicioPreferencias.guardarModoNocheAudio(true);
      await ServicioPreferencias.guardarControlesEnLineaPanel(false);
      await ServicioPreferencias.guardarBadgesEstadoHud(false);
      await ServicioPreferencias.guardarHoraYBateriaHud(false);
      await ServicioPreferencias.guardarBusquedaFinaScrubber(false);
      await ServicioPreferencias.guardarMostrarTiempoRestante(false);
      await ServicioPreferencias.guardarMostrarCapituloEnBarra(false);
      await ServicioPreferencias.guardarBarraIndiceAlfabetico(false);

      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      await ServicioPreferencias.cargarPreferenciasAvanzadas();

      expect(ServicioPreferencias.estilizadoSubtitulosNotifier.value, isFalse);
      expect(ServicioPreferencias.modoNocheAudioNotifier.value, isTrue);
      expect(ServicioPreferencias.controlesEnLineaPanelNotifier.value, isFalse);
      expect(ServicioPreferencias.badgesEstadoHudNotifier.value, isFalse);
      expect(ServicioPreferencias.horaYBateriaHudNotifier.value, isFalse);
      expect(ServicioPreferencias.busquedaFinaScrubberNotifier.value, isFalse);
      expect(ServicioPreferencias.mostrarTiempoRestanteNotifier.value, isFalse);
      expect(ServicioPreferencias.mostrarCapituloEnBarraNotifier.value, isFalse);
      expect(ServicioPreferencias.barraIndiceAlfabeticoNotifier.value, isFalse);
    });
  });

  group('Búsqueda fina activable/desactivable', () {
    test('no activa modo preciso cuando el ajuste está desactivado', () async {
      await ServicioPreferencias.guardarBusquedaFinaScrubber(false);
      final controlador = ControladorVistaPreviaScrubber();
      addTearDown(controlador.dispose);

      controlador.registrarInicioPunteroY(500.0);
      controlador.alIniciarArrastre(0.50, 600000);
      controlador.alMoverPuntero(420.0);

      expect(controlador.estado.value.enBusquedaFina, isFalse);
    });
  });

  group('PanelLateralOpciones controles en línea', () {
    testWidgets('muestra chips en línea cuando está activo y los oculta al desactivar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(840, 420);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      double velocidadAplicada = 1.0;
      bool modoNocheAplicado = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: TemasApp.temaOscuroCine,
          home: Scaffold(
            body: PanelLateralOpciones(
              velocidadActual: 1.0,
              boostAudioActual: 1.0,
              modoNocheActivo: false,
              esPantallaCompletaHorizontal: true,
              alMostrarModalVelocidad: () {},
              alCambiarVelocidadRapida: (v) => velocidadAplicada = v,
              alCambiarBoostRapido: (_) {},
              alCambiarModoNoche: (v) => modoNocheAplicado = v,
              alAlternarOrientacion: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1.5x'), findsOneWidget);
      expect(find.text('Noche'), findsOneWidget);

      await tester.tap(find.text('1.5x'));
      await tester.tap(find.text('Noche'));
      await tester.pump();
      expect(velocidadAplicada, 1.5);
      expect(modoNocheAplicado, isTrue);

      // Al desactivar el interruptor global, vuelve a la lista clásica
      await ServicioPreferencias.guardarControlesEnLineaPanel(false);
      await tester.pumpAndSettle();
      expect(find.text('Audio rápido'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('ControlesReproductor badges, capítulo y reloj restante/total', () {
    testWidgets('muestra badges, capítulo actual y alterna restante/total al tocar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(840, 420);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final estadoProgreso = ValueNotifier(
        const EstadoProgresoReproductor(posicionMs: 95000, duracionMs: 300000),
      );
      final estadoReproduccion = ValueNotifier(const EstadoReproduccionVideo());
      final capitulos = ValueNotifier(const [
        CapituloVideo(indice: 0, titulo: 'Apertura', inicioMs: 0),
        CapituloVideo(indice: 1, titulo: 'Batalla Final', inicioMs: 90000),
      ]);
      addTearDown(() {
        estadoProgreso.dispose();
        estadoReproduccion.dispose();
        capitulos.dispose();
      });

      var abrioCapitulos = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: TemasApp.temaOscuroCine,
          home: Scaffold(
            backgroundColor: Colors.black,
            body: ControlesReproductor(
              tituloVideo: 'Película Demo',
              estadoProgreso: estadoProgreso,
              estadoReproduccion: estadoReproduccion,
              capitulosNotifier: capitulos,
              pantallaBloqueada: false,
              velocidadActual: 1.5,
              boostAudioActual: 1.5,
              modoNocheActivo: true,
              aspectoActual: ModoRelacionAspecto.ajustar,
              esPantallaCompletaHorizontal: true,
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
              alMostrarModalCapitulos: () => abrioCapitulos = true,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('1.5x'), findsOneWidget);
      expect(find.text('Boost 150%'), findsOneWidget);
      expect(find.text('Noche'), findsOneWidget);
      expect(find.text('2. Batalla Final'), findsOneWidget);
      expect(find.text('- 03:25'), findsOneWidget);

      await tester.tap(find.text('2. Batalla Final'));
      await tester.pump();
      expect(abrioCapitulos, isTrue);

      // Tocar tiempo restante alterna a duración total (05:00)
      await tester.tap(find.text('- 03:25'));
      await tester.pump();
      expect(find.text('05:00'), findsOneWidget);

      // Desactivar badges y capítulo oculta ambos al instante
      await ServicioPreferencias.guardarBadgesEstadoHud(false);
      await ServicioPreferencias.guardarMostrarCapituloEnBarra(false);
      await tester.pump();
      expect(find.text('Boost 150%'), findsNothing);
      expect(find.text('2. Batalla Final'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('ModalPistasAudioSubtitulos estilizado en vivo', () {
    testWidgets('muestra u oculta controles de estilo según ajuste', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(840, 460);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final estadoPistas = ValueNotifier(
        const EstadoPistasReproductor(
          pistasSubtitulos: [
            PistaMedia(id: '1', tipo: TipoPistaMedia.subtitulo, titulo: 'Español'),
          ],
          subtituloActivoId: '1',
        ),
      );
      addTearDown(estadoPistas.dispose);

      EstiloSubtitulos? estiloRecibido;

      await tester.pumpWidget(
        MaterialApp(
          theme: TemasApp.temaOscuroCine,
          home: Scaffold(
            body: ModalPistasAudioSubtitulos(
              estadoPistasListenable: estadoPistas,
              pestanaInicial: 1,
              alSeleccionarAudio: (_) {},
              alSeleccionarSubtitulo: (_) {},
              alCambiarEstiloSubtitulos: (e) => estiloRecibido = e,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Estilo de subtítulos'), findsOneWidget);
      await tester.tap(find.text('Estilo de subtítulos'));
      await tester.pumpAndSettle();
      expect(find.text('Vista previa de subtítulos'), findsWidgets);
      expect(find.text('Tamaño'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Color de subtítulos Amarillo'));
      await tester.pump();
      expect(estiloRecibido?.colorTextoHex, '#FFFFD54F');

      // Al desactivar en Ajustes, desaparece del panel
      await ServicioPreferencias.guardarEstilizadoSubtitulos(false);
      await tester.pumpAndSettle();
      expect(find.text('Estilo de subtítulos'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Índice alfabético A-Z', () {
    test('normaliza acentos, símbolos iniciales y encuentra índice más cercano', () {
      expect(IndiceAlfabeticoUtil.obtenerLetraInicial('Árbol.mp4'), 'A');
      expect(IndiceAlfabeticoUtil.obtenerLetraInicial('[Subs] Ñandú'), 'N');
      expect(IndiceAlfabeticoUtil.obtenerLetraInicial('2026_Clip'), '#');

      final mapa = IndiceAlfabeticoUtil.construirMapaIndices([
        '01 Intro',
        'Alpha',
        'Delta',
        'Zeta',
      ]);
      expect(mapa['#'], 0);
      expect(mapa['A'], 1);
      expect(mapa['D'], 2);
      expect(mapa['Z'], 3);
      expect(IndiceAlfabeticoUtil.buscarIndiceCercano('C', mapa), 2);
    });

    testWidgets('salta en la lista al interactuar y se oculta si se desactiva', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final nombres = List<String>.generate(
        26,
        (i) => '${String.fromCharCode(65 + i)} Video $i',
      );
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: TemasApp.temaOscuroCine,
          home: Scaffold(
            body: EnvoltorioBarraIndiceAlfabetico(
              nombres: nombres,
              scrollController: controller,
              calcularOffsetParaIndice: (idx) => idx * 80.0,
              child: ListView.builder(
                controller: controller,
                itemExtent: 80,
                itemCount: nombres.length,
                itemBuilder: (_, i) => ListTile(title: Text(nombres[i])),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Z'), findsOneWidget);
      await tester.tap(find.text('Z'));
      await tester.pump();
      expect(controller.offset, greaterThan(500.0));

      await ServicioPreferencias.guardarBarraIndiceAlfabetico(false);
      await tester.pumpAndSettle();
      expect(find.text('Z'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('CapaSubtitulosEstilizados en tiempo real y blindaje Modo Noche', () {
    test('detecta errores no fatales de filtros de audio sin tumbar reproducción', () {
      expect(
        PantallaReproductor.esErrorFiltroNoFatal('Audio filter initialized failed'),
        isTrue,
      );
      expect(
        PantallaReproductor.esErrorFiltroNoFatal('Changing filters failed'),
        isTrue,
      );
      expect(
        PantallaReproductor.esErrorFiltroNoFatal('parsing the filter graph failed'),
        isTrue,
      );
      expect(
        PantallaReproductor.esErrorFiltroNoFatal('Failed to open file'),
        isFalse,
      );
    });

    testWidgets(
      'refleja cambios de color, tamaño, posición, fondo y contorno en vivo sobre el video',
      (tester) async {
        tester.view.physicalSize = const Size(800, 400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final streamCtrl = StreamController<List<String>>.broadcast();
        addTearDown(streamCtrl.close);

        await tester.pumpWidget(
          MaterialApp(
            theme: TemasApp.temaOscuroCine,
            home: Scaffold(
              backgroundColor: Colors.black,
              body: CapaSubtitulosEstilizados(
                streamSubtitulos: streamCtrl.stream,
                lineasIniciales: const ['Hola mundo en vivo'],
                estiloListenable: ServicioPreferencias.estiloSubtitulosNotifier,
                estilizadoActivoListenable:
                    ServicioPreferencias.estilizadoSubtitulosNotifier,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Hola mundo en vivo'), findsWidgets);
        final rectInicial = tester.getRect(find.text('Hola mundo en vivo').last);

        // Cambiar color a amarillo, aumentar tamaño, subir posición vertical, añadir fondo y quitar contorno
        await ServicioPreferencias.guardarEstiloSubtitulos(
          const EstiloSubtitulos(
            escala: 1.6,
            posicionVertical: 65,
            opacidadFondo: 0.70,
            grosorBorde: 0.0,
            colorTextoHex: '#FFFFD54F',
          ),
        );
        await tester.pump();

        // Con grosorBorde == 0.0 solo hay 1 Text (sin capa de contorno stroke)
        final textoWidget = tester.widget<Text>(find.text('Hola mundo en vivo'));
        expect(textoWidget.style?.color, const Color(0xFFFFD54F));
        expect(textoWidget.style?.fontSize, greaterThan(26.0));

        // Posición vertical 65 debe subir el subtítulo significativamente respecto a 95
        final rectSubido = tester.getRect(find.text('Hola mundo en vivo'));
        expect(rectSubido.bottom, lessThan(rectInicial.bottom - 80.0));

        // Nuevo diálogo llega por stream y conserva el estilo vivo
        streamCtrl.add(const ['Segunda línea dinámica']);
        await tester.pump();
        await tester.pump();
        expect(find.text('Segunda línea dinámica'), findsOneWidget);

        // Si se desactiva el estilizado en Ajustes, vuelve al color blanco por defecto
        await ServicioPreferencias.guardarEstilizadoSubtitulos(false);
        await tester.pump();
        final textosPorDefecto = tester
            .widgetList<Text>(find.text('Segunda línea dinámica'))
            .toList();
        expect(textosPorDefecto.length, 2); // contorno + relleno por defecto
        expect(textosPorDefecto.last.style?.color, const Color(0xFFFFFFFF));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
