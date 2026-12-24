import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:reproductormp4/modelos/modelo_config_pistas_video.dart';
import 'package:reproductormp4/modelos/modelo_pista_media.dart';
import 'package:reproductormp4/servicios/logica_persistencia_pistas.dart';
import 'package:reproductormp4/servicios/servicio_preferencias.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ServicioPreferencias.reiniciarInstanciaParaPruebas();
  });

  group('ConfiguracionPistasVideo', () {
    test('serializa y deserializa de forma exacta conservando todos los campos', () {
      const original = ConfiguracionPistasVideo(
        audioId: '2',
        audioIdioma: 'spa',
        audioTitulo: 'Español Latino',
        subtituloId: '3',
        subtituloIdioma: 'eng',
        subtituloTitulo: 'Inglés (PGS)',
        subtituloEsExterno: false,
        subtituloEsImagen: true,
        actualizadoEnMs: 1735000000000,
      );

      final mapa = original.aMapa();
      final restaurada = ConfiguracionPistasVideo.desdeMapa(mapa);

      expect(restaurada, equals(original));
      expect(restaurada!.tienePersonalizacion, isTrue);
      expect(restaurada.tieneAudioPersonalizado, isTrue);
      expect(restaurada.tieneSubtituloPersonalizado, isTrue);
      expect(restaurada.audioSilenciado, isFalse);
      expect(restaurada.subtituloDesactivado, isFalse);
    });

    test('reconoce silencio de audio y desactivación de subtítulos', () {
      const config = ConfiguracionPistasVideo(
        audioId: 'no',
        subtituloId: 'no',
        actualizadoEnMs: 1000,
      );

      expect(config.tieneAudioPersonalizado, isTrue);
      expect(config.audioSilenciado, isTrue);
      expect(config.tieneSubtituloPersonalizado, isTrue);
      expect(config.subtituloDesactivado, isTrue);
    });

    test('desdeMapa devuelve null cuando no hay personalización válida', () {
      expect(ConfiguracionPistasVideo.desdeMapa(null), isNull);
      expect(ConfiguracionPistasVideo.desdeMapa(const {}), isNull);
      expect(
        ConfiguracionPistasVideo.desdeMapa(const {
          'aId': 'auto',
          'sId': 'auto',
        }),
        isNull,
      );
    });
  });

  group('LogicaPersistenciaPistas.calcularPropiedadesPreApertura', () {
    test('en apertura inicial sin configuración no envía IPC extra (fast-path)', () {
      final props = LogicaPersistenciaPistas.calcularPropiedadesPreApertura(
        config: null,
        esAperturaInicial: true,
      );

      expect(props, isEmpty);
    });

    test('al cambiar de video sin configuración restablece aid/sid a auto', () {
      final props = LogicaPersistenciaPistas.calcularPropiedadesPreApertura(
        config: null,
        esAperturaInicial: false,
      );

      expect(props, {
        'aid': 'auto',
        'sid': 'auto',
        'sub-visibility': 'no',
      });
    });

    test('fija aid y sid antes de open para evitar cortes de audio y trabado de subtítulos', () {
      const config = ConfiguracionPistasVideo(
        audioId: '2',
        audioIdioma: 'spa',
        subtituloId: '1',
        subtituloIdioma: 'eng',
        subtituloEsImagen: false,
      );

      final props = LogicaPersistenciaPistas.calcularPropiedadesPreApertura(
        config: config,
        esAperturaInicial: true,
      );

      expect(props, {
        'aid': '2',
        'sid': '1',
        'sub-visibility': 'no',
      });
    });

    test('activa sub-visibility=yes pre-open cuando el subtítulo guardado es PGS/VobSub', () {
      const config = ConfiguracionPistasVideo(
        subtituloId: '3',
        subtituloEsImagen: true,
      );

      final props = LogicaPersistenciaPistas.calcularPropiedadesPreApertura(
        config: config,
        esAperturaInicial: true,
      );

      expect(props, {
        'sid': '3',
        'sub-visibility': 'yes',
      });
    });

    test('con subtítulo externo existente mantiene sid=no pre-open para evitar parpadeo incrustado', () {
      const config = ConfiguracionPistasVideo(
        audioId: '2',
        subtituloEsExterno: true,
        subtituloRutaExterna: '/storage/Movies/peli.es.srt',
      );

      final props = LogicaPersistenciaPistas.calcularPropiedadesPreApertura(
        config: config,
        esAperturaInicial: true,
        subtituloExternoExiste: true,
      );

      expect(props, {
        'aid': '2',
        'sid': 'no',
        'sub-visibility': 'no',
      });
    });
  });

  group('LogicaPersistenciaPistas.evaluarReconciliacionPostApertura', () {
    const audioEng = PistaMedia(
      id: '1',
      tipo: TipoPistaMedia.audio,
      titulo: 'English',
      idioma: 'eng',
      esPredeterminada: true,
    );
    const audioSpa = PistaMedia(
      id: '2',
      tipo: TipoPistaMedia.audio,
      titulo: 'Español Latino',
      idioma: 'spa',
    );
    const subEng = PistaMedia(
      id: '1',
      tipo: TipoPistaMedia.subtitulo,
      titulo: 'English',
      idioma: 'eng',
    );
    const subSpa = PistaMedia(
      id: '2',
      tipo: TipoPistaMedia.subtitulo,
      titulo: 'Español',
      idioma: 'spa',
    );

    test('si pre-open ya seleccionó las pistas exactas NO envía comandos (cero cortes ni trabado)', () {
      const config = ConfiguracionPistasVideo(
        audioId: '2',
        audioIdioma: 'spa',
        audioTitulo: 'Español Latino',
        subtituloId: '2',
        subtituloIdioma: 'spa',
        subtituloTitulo: 'Español',
      );
      const estado = EstadoPistasReproductor(
        pistasAudio: [audioEng, audioSpa],
        pistasSubtitulos: [subEng, subSpa],
        audioActivoId: '2',
        subtituloActivoId: '2',
      );

      final resultado =
          LogicaPersistenciaPistas.evaluarReconciliacionPostApertura(
            config: config,
            estadoActual: estado,
            motorListo: true,
            audioYaResuelto: false,
            subtituloYaResuelto: false,
            aidMpvActual: '2',
            sidMpvActual: '2',
          );

      expect(resultado.accionAudio, isA<AudioYaCoincide>());
      expect(resultado.accionSubtitulo, isA<SubtituloYaCoincide>());
    });

    test('espera limpiamente si track-list aún llegó vacío antes de cerrar verificación', () {
      const config = ConfiguracionPistasVideo(
        audioId: '2',
        subtituloId: '2',
      );
      const estadoVacio = EstadoPistasReproductor(cargando: true);

      final resultado =
          LogicaPersistenciaPistas.evaluarReconciliacionPostApertura(
            config: config,
            estadoActual: estadoVacio,
            motorListo: false,
            audioYaResuelto: false,
            subtituloYaResuelto: false,
          );

      expect(resultado.accionAudio, isA<AudioEsperandoPistas>());
      expect(resultado.accionSubtitulo, isA<SubtituloEsperandoPistas>());
    });

    test('resuelve pista por idioma y título si el archivo cambió el orden de IDs', () {
      const config = ConfiguracionPistasVideo(
        audioId: '2',
        audioIdioma: 'spa',
        audioTitulo: 'Español Latino',
        subtituloId: '2',
        subtituloIdioma: 'es',
        subtituloTitulo: 'Español',
      );
      // Archivo remuxeado: Español ahora está en el ID 1
      const estadoRemux = EstadoPistasReproductor(
        pistasAudio: [
          PistaMedia(
            id: '1',
            tipo: TipoPistaMedia.audio,
            titulo: 'Español Latino',
            idioma: 'es',
          ),
          PistaMedia(
            id: '2',
            tipo: TipoPistaMedia.audio,
            titulo: 'English',
            idioma: 'eng',
            estaSeleccionada: true,
          ),
        ],
        pistasSubtitulos: [
          PistaMedia(
            id: '1',
            tipo: TipoPistaMedia.subtitulo,
            titulo: 'Español',
            idioma: 'spa',
          ),
          PistaMedia(
            id: '2',
            tipo: TipoPistaMedia.subtitulo,
            titulo: 'English',
            idioma: 'eng',
            estaSeleccionada: true,
          ),
        ],
        audioActivoId: '2',
        subtituloActivoId: '2',
      );

      final resultado =
          LogicaPersistenciaPistas.evaluarReconciliacionPostApertura(
            config: config,
            estadoActual: estadoRemux,
            motorListo: true,
            audioYaResuelto: false,
            subtituloYaResuelto: false,
            aidMpvActual: '2',
            sidMpvActual: '2',
          );

      expect(resultado.accionAudio, isA<AudioAplicarPista>());
      expect((resultado.accionAudio as AudioAplicarPista).pista.id, '1');
      expect(resultado.accionSubtitulo, isA<SubtituloAplicarPista>());
      expect(
        (resultado.accionSubtitulo as SubtituloAplicarPista).pista.id,
        '1',
      );
    });

    test('red de seguridad: si el ID de audio guardado desapareció, recupera la pista por defecto en lugar de dejar silencio', () {
      const config = ConfiguracionPistasVideo(
        audioId: '3',
        audioIdioma: 'jpn',
        audioTitulo: 'Japonés',
      );
      const estadoSoloUno = EstadoPistasReproductor(
        pistasAudio: [audioEng],
        audioActivoId: '1',
      );

      final resultado =
          LogicaPersistenciaPistas.evaluarReconciliacionPostApertura(
            config: config,
            estadoActual: estadoSoloUno,
            motorListo: true,
            audioYaResuelto: false,
            subtituloYaResuelto: false,
            aidMpvActual: '3',
          );

      expect(resultado.accionAudio, isA<AudioAplicarPista>());
      expect((resultado.accionAudio as AudioAplicarPista).pista.id, '1');
    });

    test('solicita cargar subtítulo externo una sola vez cuando existe y aún no está en track-list', () {
      const config = ConfiguracionPistasVideo(
        subtituloEsExterno: true,
        subtituloRutaExterna: '/storage/Movies/anime_ep1.es.ass',
        subtituloTitulo: 'anime_ep1.es.ass',
      );
      const estado = EstadoPistasReproductor(
        pistasAudio: [audioEng],
        pistasSubtitulos: [subEng],
        audioActivoId: '1',
        subtituloActivoId: 'no',
      );

      final resultado =
          LogicaPersistenciaPistas.evaluarReconciliacionPostApertura(
            config: config,
            estadoActual: estado,
            motorListo: true,
            audioYaResuelto: false,
            subtituloYaResuelto: false,
            subtituloExternoExiste: true,
          );

      expect(resultado.accionSubtitulo, isA<SubtituloCargarExterno>());
      final cargar = resultado.accionSubtitulo as SubtituloCargarExterno;
      expect(cargar.rutaExterna, '/storage/Movies/anime_ep1.es.ass');
      expect(cargar.titulo, 'anime_ep1.es.ass');
    });

    test('mantiene subtítulos desactivados sin re-invocar libmpv si ya están en no', () {
      const config = ConfiguracionPistasVideo(subtituloId: 'no');
      const estado = EstadoPistasReproductor(
        pistasAudio: [audioEng],
        pistasSubtitulos: [subEng, subSpa],
        audioActivoId: '1',
        subtituloActivoId: 'no',
      );

      final resultado =
          LogicaPersistenciaPistas.evaluarReconciliacionPostApertura(
            config: config,
            estadoActual: estado,
            motorListo: true,
            audioYaResuelto: false,
            subtituloYaResuelto: false,
            sidMpvActual: 'no',
          );

      expect(resultado.accionSubtitulo, isA<SubtituloYaCoincide>());
    });

    test('construirActualizacionAudio y Subtitulo preservan la selección complementaria', () {
      final trasAudio = LogicaPersistenciaPistas.construirActualizacionAudio(
        previa: null,
        pista: audioSpa,
        ahoraMs: 100,
      );
      final trasAmbos = LogicaPersistenciaPistas.construirActualizacionSubtitulo(
        previa: trasAudio,
        pista: subSpa,
        ahoraMs: 200,
      );

      expect(trasAmbos.audioId, '2');
      expect(trasAmbos.audioIdioma, 'spa');
      expect(trasAmbos.subtituloId, '2');
      expect(trasAmbos.subtituloIdioma, 'spa');
      expect(trasAmbos.actualizadoEnMs, 200);

      // Desactivar subtítulos conserva el audio elegido
      final sinSubs = LogicaPersistenciaPistas.construirActualizacionSubtitulo(
        previa: trasAmbos,
        pista: null,
        ahoraMs: 300,
      );
      expect(sinSubs.audioId, '2');
      expect(sinSubs.subtituloId, 'no');
      expect(sinSubs.subtituloDesactivado, isTrue);
    });
  });

  group('ServicioPreferencias - Caché de pistas por video', () {
    test('guarda y recupera configuración independiente por video incluso tras reiniciar caché en RAM', () async {
      const videoA = '/storage/Movies/pelicula_dual.mkv';
      const videoB = '/storage/Movies/anime_sub.mkv';

      const configA = ConfiguracionPistasVideo(
        audioId: '2',
        audioIdioma: 'spa',
        audioTitulo: 'Español',
        subtituloId: 'no',
        actualizadoEnMs: 1000,
      );
      const configB = ConfiguracionPistasVideo(
        audioId: '1',
        audioIdioma: 'jpn',
        audioTitulo: 'Japonés',
        subtituloId: '2',
        subtituloIdioma: 'spa',
        subtituloTitulo: 'Español Latino',
        actualizadoEnMs: 2000,
      );

      await ServicioPreferencias.guardarConfiguracionPistasVideo(videoA, configA);
      await ServicioPreferencias.guardarConfiguracionPistasVideo(videoB, configB);
      await ServicioPreferencias.esperarEscriturasPendientes();

      // Simular cierre y reapertura de la app (vaciar caché en RAM manteniendo disco)
      ServicioPreferencias.reiniciarInstanciaParaPruebas();

      expect(
        await ServicioPreferencias.obtenerConfiguracionPistasVideo(videoA),
        equals(configA),
      );
      expect(
        await ServicioPreferencias.obtenerConfiguracionPistasVideo(videoB),
        equals(configB),
      );
      expect(
        await ServicioPreferencias.obtenerConfiguracionPistasVideo('/storage/otro.mp4'),
        isNull,
      );
    });

    test('escrituras rápidas consecutivas de audio y subtítulos se serializan sin pérdida', () async {
      const ruta = '/storage/Movies/serie_ep1.mkv';
      const soloAudio = ConfiguracionPistasVideo(
        audioId: '2',
        audioIdioma: 'eng',
        actualizadoEnMs: 100,
      );
      const audioYSub = ConfiguracionPistasVideo(
        audioId: '2',
        audioIdioma: 'eng',
        subtituloId: '1',
        subtituloIdioma: 'spa',
        actualizadoEnMs: 200,
      );

      final f1 = ServicioPreferencias.guardarConfiguracionPistasVideo(
        ruta,
        soloAudio,
      );
      final f2 = ServicioPreferencias.guardarConfiguracionPistasVideo(
        ruta,
        audioYSub,
      );
      await Future.wait([f1, f2]);
      await ServicioPreferencias.esperarEscriturasPendientes();

      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      final leida = await ServicioPreferencias.obtenerConfiguracionPistasVideo(
        ruta,
      );
      expect(leida, equals(audioYSub));
    });

    test('migrarRutaVideo y migrarPrefijoCarpeta conservan la caché de pistas y subtítulos externos', () async {
      const rutaOriginal = '/storage/Anime/Temp1/ep01.mkv';
      const subExterno = '/storage/Anime/Temp1/ep01.es.srt';
      const config = ConfiguracionPistasVideo(
        audioId: '2',
        audioIdioma: 'jpn',
        subtituloEsExterno: true,
        subtituloRutaExterna: subExterno,
        subtituloTitulo: 'ep01.es.srt',
        actualizadoEnMs: 5000,
      );

      await ServicioPreferencias.guardarConfiguracionPistasVideo(
        rutaOriginal,
        config,
      );
      await ServicioPreferencias.esperarEscriturasPendientes();

      // 1. Renombrar archivo individual
      const rutaRenombrada = '/storage/Anime/Temp1/Episodio_01.mkv';
      await ServicioPreferencias.migrarRutaVideo(rutaOriginal, rutaRenombrada);

      expect(
        await ServicioPreferencias.obtenerConfiguracionPistasVideo(rutaOriginal),
        isNull,
      );
      final trasRenombrar =
          await ServicioPreferencias.obtenerConfiguracionPistasVideo(
            rutaRenombrada,
          );
      expect(trasRenombrar, equals(config));

      // 2. Renombrar carpeta contenedora (migra video y ruta de subtítulo externo)
      await ServicioPreferencias.migrarPrefijoCarpeta(
        '/storage/Anime/Temp1',
        '/storage/Anime/Temporada_1',
      );

      const rutaFinal = '/storage/Anime/Temporada_1/Episodio_01.mkv';
      final trasCarpeta =
          await ServicioPreferencias.obtenerConfiguracionPistasVideo(rutaFinal);
      expect(trasCarpeta, isNotNull);
      expect(trasCarpeta!.audioId, '2');
      expect(
        trasCarpeta.subtituloRutaExterna,
        '/storage/Anime/Temporada_1/ep01.es.srt',
      );
    });

    test('aplica límite LRU de 500 entradas conservando las más recientes', () async {
      for (var i = 0; i < ServicioPreferencias.maxEntradasCachePistasVideos + 10; i++) {
        await ServicioPreferencias.guardarConfiguracionPistasVideo(
          '/storage/video_$i.mkv',
          ConfiguracionPistasVideo(
            audioId: '2',
            actualizadoEnMs: 1000 + i,
          ),
        );
      }
      await ServicioPreferencias.esperarEscriturasPendientes();
      ServicioPreferencias.reiniciarInstanciaParaPruebas();

      // Los 10 más antiguos (0..9) deben haber sido purgados; los recientes permanecen
      expect(
        await ServicioPreferencias.obtenerConfiguracionPistasVideo('/storage/video_0.mkv'),
        isNull,
      );
      expect(
        await ServicioPreferencias.obtenerConfiguracionPistasVideo('/storage/video_9.mkv'),
        isNull,
      );
      expect(
        await ServicioPreferencias.obtenerConfiguracionPistasVideo(
          '/storage/video_${ServicioPreferencias.maxEntradasCachePistasVideos + 9}.mkv',
        ),
        isNotNull,
      );
    });

    test('marcarVideoCompletado(true) borra la caché de pistas del video sin afectar otros videos', () async {
      const videoVisto = '/storage/Movies/visto.mkv';
      const videoEnCurso = '/storage/Movies/en_curso.mkv';
      const configVisto = ConfiguracionPistasVideo(
        audioId: '2',
        audioIdioma: 'spa',
        subtituloId: '1',
        subtituloIdioma: 'eng',
        actualizadoEnMs: 1000,
      );
      const configEnCurso = ConfiguracionPistasVideo(
        audioId: '1',
        audioIdioma: 'jpn',
        subtituloId: '2',
        subtituloIdioma: 'spa',
        actualizadoEnMs: 2000,
      );

      await ServicioPreferencias.guardarConfiguracionPistasVideo(
        videoVisto,
        configVisto,
      );
      await ServicioPreferencias.guardarConfiguracionPistasVideo(
        videoEnCurso,
        configEnCurso,
      );

      // Marcar como Visto limpia la caché solo de ese video (RAM y disco)
      await ServicioPreferencias.marcarVideoCompletado(
        videoVisto,
        duracionTotalMs: 3600000,
        completado: true,
      );
      await ServicioPreferencias.esperarEscriturasPendientes();

      expect(
        await ServicioPreferencias.obtenerConfiguracionPistasVideo(videoVisto),
        isNull,
      );
      expect(
        await ServicioPreferencias.obtenerConfiguracionPistasVideo(videoEnCurso),
        equals(configEnCurso),
      );

      // Confirmar persistencia en disco tras simular reinicio de app
      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      expect(
        await ServicioPreferencias.obtenerConfiguracionPistasVideo(videoVisto),
        isNull,
      );
      expect(
        await ServicioPreferencias.obtenerConfiguracionPistasVideo(videoEnCurso),
        equals(configEnCurso),
      );

      // Si días después se vuelve a ver y configurar, se guarda nuevamente en caché
      const nuevaConfig = ConfiguracionPistasVideo(
        audioId: '2',
        audioIdioma: 'eng',
        subtituloId: 'no',
        actualizadoEnMs: 9000,
      );
      await ServicioPreferencias.guardarConfiguracionPistasVideo(
        videoVisto,
        nuevaConfig,
      );
      await ServicioPreferencias.esperarEscriturasPendientes();
      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      expect(
        await ServicioPreferencias.obtenerConfiguracionPistasVideo(videoVisto),
        equals(nuevaConfig),
      );
    });

    test('borrarProgresoVideo conserva intacta la caché de pistas de audio y subtítulos', () async {
      const ruta = '/storage/Movies/reiniciar_progreso.mkv';
      const config = ConfiguracionPistasVideo(
        audioId: '2',
        audioIdioma: 'spa',
        subtituloId: '1',
        subtituloIdioma: 'spa',
        actualizadoEnMs: 4000,
      );

      await ServicioPreferencias.guardarProgresoVideo(
        rutaVideo: ruta,
        posicionMs: 60000,
        duracionTotalMs: 1200000,
      );
      await ServicioPreferencias.guardarConfiguracionPistasVideo(ruta, config);
      await ServicioPreferencias.borrarProgresoVideo(ruta);
      await ServicioPreferencias.esperarEscriturasPendientes();

      ServicioPreferencias.reiniciarInstanciaParaPruebas();
      expect(await ServicioPreferencias.obtenerPosicionGuardada(ruta), 0);
      expect(
        await ServicioPreferencias.obtenerConfiguracionPistasVideo(ruta),
        equals(config),
      );
    });
  });
}
