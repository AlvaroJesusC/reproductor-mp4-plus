import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:reproductormp4/modelos/modelo_carpeta_video.dart';
import 'package:reproductormp4/modelos/modelo_video.dart';
import 'package:reproductormp4/modulos/telegram/boton_bandeja_telegram.dart';
import 'package:reproductormp4/modulos/telegram/modal_video_compartido.dart';
import 'package:reproductormp4/modulos/telegram/modelo_video_compartido.dart';
import 'package:reproductormp4/modulos/telegram/servicio_bandeja_telegram.dart';
import 'package:reproductormp4/servicios/servicio_preferencias.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ServicioPreferencias.reiniciarInstanciaParaPruebas();
    ServicioBandejaTelegram.estadoNotifier.value = EstadoBandejaTelegram.vacio;
  });

  group('ServicioBandejaTelegram - detección de rutas y etiquetas', () {
    test('detecta correctamente rutas de Telegram en Android', () {
      expect(
        ServicioBandejaTelegram.esRutaDeTelegram(
          '/storage/emulated/0/Movies/Telegram/episodio01.mp4',
        ),
        isTrue,
      );
      expect(
        ServicioBandejaTelegram.esRutaDeTelegram(
          '/storage/emulated/0/Download/Telegram/clip.mkv',
        ),
        isTrue,
      );
      expect(
        ServicioBandejaTelegram.esRutaDeTelegram(
          '/storage/emulated/0/Telegram/Telegram Video/demo.mp4',
        ),
        isTrue,
      );
      expect(
        ServicioBandejaTelegram.esRutaDeTelegram(
          '/storage/emulated/0/Movies/Anime/episodio01.mp4',
        ),
        isFalse,
      );
    });

    test('formatea etiqueta corta legible sin prefijo /storage/emulated/0/', () {
      expect(
        ServicioBandejaTelegram.etiquetaOrigenTelegram(
          '/storage/emulated/0/Movies/Telegram/video.mp4',
        ),
        'Movies / Telegram',
      );
      expect(
        ServicioBandejaTelegram.etiquetaOrigenTelegram(
          '/storage/emulated/0/Download/Telegram/video.mp4',
        ),
        'Download / Telegram',
      );
    });
  });

  group('ModeloVideoCompartido - parseo y propiedades', () {
    test('parsea lote compartido con metadatos y calcula nombre/extensión', () {
      final lote = LoteCompartidoRecibido.desdeMapa({
        'accion': 'compartir',
        'timestampMs': 1700000000000,
        'videos': [
          {
            'uri': 'content://org.telegram.messenger.provider/media/123',
            'nombre': 'Capitulo_05_HD.mkv',
            'tamanoBytes': 250 * 1024 * 1024,
            'duracionMs': 1445000,
            'mimeType': 'video/x-matroska',
          },
        ],
      });

      expect(lote.esReproduccionDirecta, isFalse);
      expect(lote.esUnico, isTrue);
      expect(lote.videos.first.nombreSinExtension, 'Capitulo_05_HD');
      expect(lote.videos.first.extensionConPunto, '.mkv');
      expect(lote.videos.first.tamanoLegible, '250.0 MB');
      expect(lote.videos.first.duracionLegible, '24:05');
    });

    test('mueve y renombra video sin dejar duplicados en disco', () async {
      final dirTemp = await Directory.systemTemp.createTemp(
        'telegram_inbox_test_',
      );
      addTearDown(() async {
        if (await dirTemp.exists()) {
          await dirTemp.delete(recursive: true);
        }
      });

      final dirTelegram = await Directory(
        p.join(dirTemp.path, 'Telegram'),
      ).create();
      final dirDestino = await Directory(
        p.join(dirTemp.path, 'Anime'),
      ).create();

      final archivoOrigen = File(p.join(dirTelegram.path, 'VID_001.mp4'));
      await archivoOrigen.writeAsBytes(List<int>.filled(64, 7));

      final video = await ModeloVideo.desdeArchivoAsync(archivoOrigen);
      final resultado = await ServicioBandejaTelegram.moverVideosACarpeta(
        videos: [video],
        directorioDestino: dirDestino.path,
        nuevoNombreSinExtParaUnico: 'Episodio 01',
      );

      expect(resultado.exito, isTrue);
      expect(await archivoOrigen.exists(), isFalse);
      expect(
        await File(p.join(dirDestino.path, 'Episodio 01.mp4')).exists(),
        isTrue,
      );

      final recientes =
          await ServicioBandejaTelegram.obtenerCarpetasRecientesDestino();
      expect(recientes, contains(dirDestino.path));
    });
  });

  group('Widgets del módulo Telegram', () {
    testWidgets('BotonBandejaTelegram ilumina con badge cuando hay nuevos', (
      tester,
    ) async {
      var pulsado = false;
      final videoFake = ModeloVideo(
        id: '/storage/emulated/0/Movies/Telegram/nuevo.mp4',
        ruta: '/storage/emulated/0/Movies/Telegram/nuevo.mp4',
        nombre: 'nuevo.mp4',
        nombreSinExtension: 'nuevo',
        tamanoBytes: 15 * 1024 * 1024,
        fechaModificacion: DateTime(2026, 12, 30),
        carpetaContenedora: 'Telegram',
        extension: 'mp4',
      );

      ServicioBandejaTelegram.estadoNotifier.value = EstadoBandejaTelegram(
        videos: [videoFake],
        rutasNuevas: {videoFake.ruta},
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              appBar: AppBar(
                actions: [
                  BotonBandejaTelegram(alPresionar: () => pulsado = true),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('1'), findsOneWidget);
      await tester.tap(find.byType(BotonBandejaTelegram));
      await tester.pump();
      expect(pulsado, isTrue);

      // Al marcar como vistos, mantiene el contador pero sin nuevas rutas
      await ServicioBandejaTelegram.marcarActualesComoVistos();
      await tester.pump();
      expect(ServicioBandejaTelegram.estadoNotifier.value.tieneNuevos, isFalse);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('ModalVideoCompartido renderiza sin overflow con acciones', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2280);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final lote = const LoteCompartidoRecibido(
        accion: 'compartir',
        timestampMs: 1700000000000,
        videos: [
          VideoCompartidoRecibido(
            uri: 'content://telegram/video/1',
            nombre: 'Pelicula_Prueba.mp4',
            tamanoBytes: 180 * 1024 * 1024,
            duracionMs: 3600000,
          ),
        ],
      );

      final carpetas = [
        ModeloCarpetaVideo(
          ruta: '/storage/emulated/0/Movies/Peliculas',
          nombre: 'Peliculas',
          videos: const [],
          cantidadVideosTotal: 12,
        ),
        ModeloCarpetaVideo(
          ruta: '/storage/emulated/0/Movies/Anime',
          nombre: 'Anime',
          videos: const [],
          cantidadVideosTotal: 24,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  ModalVideoCompartido.mostrar(
                    context,
                    lote: lote,
                    carpetasBiblioteca: carpetas,
                  );
                },
                child: const Text('Abrir modal'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir modal'));
      await tester.pumpAndSettle();

      expect(find.text('Video recibido'), findsOneWidget);
      expect(find.text('Solo ver'), findsOneWidget);
      expect(find.text('Peliculas'), findsWidgets);
      expect(find.text('Anime'), findsWidgets);
    });
  });
}
