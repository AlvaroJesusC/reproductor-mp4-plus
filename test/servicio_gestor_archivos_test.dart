import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:reproductormp4/modelos/modelo_carpeta_video.dart';
import 'package:reproductormp4/servicios/servicio_gestor_archivos.dart';
import 'package:reproductormp4/servicios/servicio_preferencias.dart';
import 'package:reproductormp4/widgets/dialogos_gestor_archivos.dart';
import 'package:reproductormp4/widgets/tarjeta_carpeta.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ServicioPreferencias.reiniciarInstanciaParaPruebas();
    ServicioGestorArchivos.reiniciarParaPruebas();
    tempRoot = await Directory.systemTemp.createTemp('reproductormp4_fs_test_');
  });

  tearDown(() async {
    ServicioGestorArchivos.reiniciarParaPruebas();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('ServicioGestorArchivos - Validación y operaciones reales', () {
    test('validarNombre rechaza vacíos, puntos reservados y caracteres inválidos', () {
      expect(ServicioGestorArchivos.validarNombre(''), isNotNull);
      expect(ServicioGestorArchivos.validarNombre('   '), isNotNull);
      expect(ServicioGestorArchivos.validarNombre('.'), isNotNull);
      expect(ServicioGestorArchivos.validarNombre('..'), isNotNull);
      expect(ServicioGestorArchivos.validarNombre('Serie/Cap1'), isNotNull);
      expect(ServicioGestorArchivos.validarNombre('Video:1'), isNotNull);
      expect(ServicioGestorArchivos.validarNombre('Películas 2026'), isNull);
    });

    test('crearCarpeta crea subcarpeta y rechaza duplicados', () async {
      final r1 = await ServicioGestorArchivos.crearCarpeta(
        directorioPadre: tempRoot.path,
        nombreCarpeta: 'Temporada 1',
      );
      expect(r1.exito, isTrue);
      expect(r1.rutaResultante, isNotNull);
      expect(await Directory(r1.rutaResultante!).exists(), isTrue);

      final r2 = await ServicioGestorArchivos.crearCarpeta(
        directorioPadre: tempRoot.path,
        nombreCarpeta: 'Temporada 1',
      );
      expect(r2.exito, isFalse);
    });

    test('renombrarCarpeta renombra en disco y migra progreso, favoritos, historial y carpeta raíz', () async {
      final carpetaOriginal = await Directory(
        p.join(tempRoot.path, 'Anime'),
      ).create();
      final videoOriginal = File(p.join(carpetaOriginal.path, 'ep01.mp4'));
      await videoOriginal.writeAsBytes([1, 2, 3, 4]);

      await ServicioPreferencias.guardarCarpetaRaizPersonalizada(
        carpetaOriginal.path,
      );
      await ServicioPreferencias.guardarProgresoVideo(
        rutaVideo: videoOriginal.path,
        posicionMs: 45000,
        duracionTotalMs: 120000,
      );
      await ServicioPreferencias.alternarFavorito(videoOriginal.path);
      ServicioGestorArchivos.copiarVideos([videoOriginal.path]);

      final res = await ServicioGestorArchivos.renombrarCarpeta(
        rutaActual: carpetaOriginal.path,
        nuevoNombre: 'Anime HD',
      );
      expect(res.exito, isTrue);

      final nuevaCarpeta = p.join(tempRoot.path, 'Anime HD');
      final nuevoVideo = p.join(nuevaCarpeta, 'ep01.mp4');
      expect(res.rutaResultante, nuevaCarpeta);
      expect(await Directory(nuevaCarpeta).exists(), isTrue);
      expect(await File(nuevoVideo).exists(), isTrue);

      // Metadatos migrados automáticamente a la nueva ruta
      expect(await ServicioPreferencias.obtenerPosicionGuardada(nuevoVideo), 45000);
      expect(await ServicioPreferencias.obtenerDuracionGuardada(nuevoVideo), 120000);
      expect(await ServicioPreferencias.esFavorito(nuevoVideo), isTrue);
      expect(await ServicioPreferencias.obtenerHistorialRutas(), contains(nuevoVideo));
      expect(
        await ServicioPreferencias.obtenerCarpetaRaizPersonalizada(),
        nuevaCarpeta,
      );
      expect(
        ServicioGestorArchivos.portapapelesNotifier.value?.rutasOrigen,
        [nuevoVideo],
      );
    });

    test('renombrarVideo preserva extensión sin duplicarla y migra progreso', () async {
      final video = File(p.join(tempRoot.path, 'clip_01.mkv'));
      await video.writeAsBytes([10, 20, 30]);

      await ServicioPreferencias.guardarProgresoVideo(
        rutaVideo: video.path,
        posicionMs: 12000,
        duracionTotalMs: 60000,
      );

      final res = await ServicioGestorArchivos.renombrarVideo(
        rutaActual: video.path,
        nuevoNombreSinExtension: 'Capitulo Final.mkv',
      );
      expect(res.exito, isTrue);

      final esperada = p.join(tempRoot.path, 'Capitulo Final.mkv');
      expect(res.rutaResultante, esperada);
      expect(await File(esperada).exists(), isTrue);
      expect(await video.exists(), isFalse);
      expect(await ServicioPreferencias.obtenerPosicionGuardada(esperada), 12000);
    });

    test('cortar y pegar mueve videos, migra progreso, resuelve colisiones y limpia portapapeles', () async {
      final origen = await Directory(p.join(tempRoot.path, 'Origen')).create();
      final destino = await Directory(p.join(tempRoot.path, 'Destino')).create();

      final videoA = File(p.join(origen.path, 'peli.mp4'));
      await videoA.writeAsBytes([1, 2, 3, 4, 5]);
      // Crear colisión previa en destino
      final colision = File(p.join(destino.path, 'peli.mp4'));
      await colision.writeAsBytes([9, 9]);

      await ServicioPreferencias.guardarProgresoVideo(
        rutaVideo: videoA.path,
        posicionMs: 30000,
        duracionTotalMs: 90000,
      );

      ServicioGestorArchivos.cortarVideos([videoA.path]);
      expect(
        ServicioGestorArchivos.portapapelesNotifier.value?.operacion,
        OperacionPortapapeles.cortar,
      );

      final res = await ServicioGestorArchivos.pegarPortapapelesEn(destino.path);
      expect(res.exito, isTrue);
      expect(res.exitosos, 1);

      final esperado = p.join(destino.path, 'peli (1).mp4');
      expect(res.rutaResultante, esperado);
      expect(await File(esperado).exists(), isTrue);
      expect(await videoA.exists(), isFalse);
      expect(await File(esperado).readAsBytes(), [1, 2, 3, 4, 5]);
      expect(await ServicioPreferencias.obtenerPosicionGuardada(esperado), 30000);
      expect(ServicioGestorArchivos.portapapelesNotifier.value, isNull);
    });

    test('copiar y pegar duplica el archivo manteniendo el original y el portapapeles', () async {
      final carpeta = await Directory(p.join(tempRoot.path, 'Videos')).create();
      final video = File(p.join(carpeta.path, 'demo.mp4'));
      await video.writeAsBytes([7, 8, 9, 10]);
      await ServicioPreferencias.guardarDuracionVideo(video.path, 75000);

      ServicioGestorArchivos.copiarVideos([video.path]);
      final res = await ServicioGestorArchivos.pegarPortapapelesEn(carpeta.path);

      expect(res.exito, isTrue);
      final copia = p.join(carpeta.path, 'demo (1).mp4');
      expect(res.rutaResultante, copia);
      expect(await video.exists(), isTrue);
      expect(await File(copia).exists(), isTrue);
      expect(await File(copia).readAsBytes(), [7, 8, 9, 10]);
      expect(await ServicioPreferencias.obtenerDuracionGuardada(copia), 75000);
      // En modo copiar el portapapeles permanece disponible para pegar en más carpetas
      expect(ServicioGestorArchivos.portapapelesNotifier.value, isNotNull);
    });
  });

  group('Widgets del gestor de archivos', () {
    testWidgets('BarraPortapapelesArchivos aparece al cortar/copiar y permite pegar o cancelar', (tester) async {
      var pego = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BarraPortapapelesArchivos(
              nombreDestino: 'Películas',
              alPegarAqui: () => pego = true,
            ),
          ),
        ),
      );

      expect(find.text('Pegar aquí'), findsNothing);

      ServicioGestorArchivos.cortarVideos(['/storage/emulated/0/Movies/a.mp4']);
      await tester.pumpAndSettle();

      expect(find.text('1 video cortado'), findsOneWidget);
      expect(find.text('Pegar aquí'), findsOneWidget);

      await tester.tap(find.text('Pegar aquí'));
      expect(pego, isTrue);

      await tester.tap(find.byTooltip('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('Pegar aquí'), findsNothing);
    });

    testWidgets('TarjetaCarpeta muestra Renombrar carpeta y Pegar aquí cuando hay portapapeles', (tester) async {
      var renombro = false;
      var pego = false;
      ServicioGestorArchivos.copiarVideos(['/a/v1.mp4', '/a/v2.mp4']);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TarjetaCarpeta(
              carpeta: ModeloCarpetaVideo(
                ruta: '/storage/emulated/0/Movies/Series',
                nombre: 'Series',
                videos: [],
                cantidadVideosTotal: 3,
              ),
              alPresionar: () {},
              alRenombrar: () => renombro = true,
              alPegarAqui: () => pego = true,
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Renombrar carpeta'), findsOneWidget);
      expect(find.text('Pegar aquí (2)'), findsOneWidget);

      await tester.tap(find.text('Renombrar carpeta'));
      await tester.pumpAndSettle();
      expect(renombro, isTrue);

      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pegar aquí (2)'));
      await tester.pumpAndSettle();
      expect(pego, isTrue);
    });
  });
}
