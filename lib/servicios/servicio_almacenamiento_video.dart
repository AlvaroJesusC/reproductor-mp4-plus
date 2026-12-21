import 'dart:io';
import 'dart:isolate';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import '../modelos/modelo_carpeta_video.dart';
import '../modelos/modelo_orden_videos.dart';
import '../modelos/modelo_video.dart';
import 'servicio_duracion_video.dart';
import 'servicio_preferencias.dart';

/// Servicio de alto rendimiento para escanear, organizar y explorar jerárquicamente carpetas y videos de forma no bloqueante.
class ServicioAlmacenamientoVideo {
  static const MethodChannel _canalMetadatos = MethodChannel(
    'com.example.reproductormp4/metadatos',
  );

  /// Completa en segundo plano las duraciones faltantes (duracionTotalMs <= 0)
  /// usando MediaMetadataRetriever nativo en Android y las guarda en caché local.
  static Future<bool> completarDuracionesFaltantes(
    List<ModeloVideo> videos,
  ) async {
    if (!Platform.isAndroid || videos.isEmpty) return false;
    final pendientes = videos.where((v) => v.duracionTotalMs <= 0).toList();
    if (pendientes.isEmpty) return false;

    final Map<String, int> descubiertas = {};
    const tamanoLote = 8;
    for (int i = 0; i < pendientes.length; i += tamanoLote) {
      final fin = (i + tamanoLote).clamp(0, pendientes.length);
      final lote = pendientes.sublist(i, fin);
      try {
        final resultado = await _canalMetadatos.invokeMapMethod<String, dynamic>(
          'obtenerDuraciones',
          {'rutas': lote.map((v) => v.ruta).toList()},
        );
        if (resultado == null) continue;
        for (final video in lote) {
          final valor = resultado[video.ruta];
          if (valor is int && valor > 0) {
            video.duracionTotalMs = valor;
            descubiertas[video.ruta] = valor;
          }
        }
      } catch (_) {
        break;
      }
    }

    if (descubiertas.isNotEmpty) {
      await ServicioPreferencias.guardarDuracionesEnLote(descubiertas);
      return true;
    }
    return false;
  }

  /// Extensiones de video soportadas.
  static const Set<String> extensionesSoportadas = {
    'mp4',
    'mkv',
    'avi',
    'mov',
    'webm',
    'flv',
    '3gp',
    'm4v',
    'ts',
    'wmv',
    'mpg',
    'mpeg',
    'vob',
    'ogv',
  };

  /// Carpetas comunes del almacenamiento de Android.
  static const List<String> carpetasComunesAndroid = [
    '/storage/emulated/0/Movies',
    '/storage/emulated/0/Download',
    '/storage/emulated/0/DCIM/Camera',
    '/storage/emulated/0/DCIM',
    '/storage/emulated/0/Videos',
    '/storage/emulated/0/WhatsApp/Media/WhatsApp Video',
    '/storage/emulated/0/Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Video',
    '/storage/emulated/0/Telegram/Telegram Video',
    '/storage/emulated/0/Snapchat',
  ];

  // Caché en memoria para conteos de carpetas (evita re-escanear el disco repetidamente)
  static final Map<String, ({int carpetas, int videos})>
  _cacheConteoDirectorios = {};

  /// Limpia la caché en memoria cuando se fuerza actualización manual.
  static void limpiarCache() {
    _cacheConteoDirectorios.clear();
  }

  /// Abre el selector nativo para que el usuario elija su carpeta personalizada.
  static Future<String?> seleccionarCarpetaPersonalizada() async {
    try {
      final String? rutaSeleccionada = await FilePicker.platform
          .getDirectoryPath();
      if (rutaSeleccionada != null && rutaSeleccionada.isNotEmpty) {
        limpiarCache();
        await ServicioPreferencias.guardarCarpetaRaizPersonalizada(
          rutaSeleccionada,
        );
        return rutaSeleccionada;
      }
    } catch (_) {}
    return null;
  }

  /// Explora un directorio específico de forma jerárquica en un [Isolate]
  /// secundario (cero I/O de disco ni ordenación pesada en el hilo de UI).
  static Future<ResultadoExploracionDirectorio> explorarDirectorioJerarquico(
    String rutaDirectorio, {
    bool mostrarOcultos = false,
    CriterioOrdenVideos? criterioOrden,
  }) async {
    final criterio =
        criterioOrden ?? await ServicioPreferencias.obtenerCriterioOrdenVideos();
    final cacheConteoCopia = Map<String, ({int carpetas, int videos})>.from(
      _cacheConteoDirectorios,
    );

    final respuesta = await Isolate.run(
      () => _explorarDirectorioEnIsolate(
        rutaDirectorio: rutaDirectorio,
        mostrarOcultos: mostrarOcultos,
        criterio: criterio,
        cacheConteoExistente: cacheConteoCopia,
      ),
    );

    if (respuesta.nuevosConteos.isNotEmpty) {
      _cacheConteoDirectorios.addAll(respuesta.nuevosConteos);
    }

    final videosDirectos = respuesta.resultado.videosDirectos;
    if (videosDirectos.isNotEmpty) {
      await ServicioPreferencias.enriquecerVideosConProgreso(videosDirectos);
      final favoritos = await ServicioPreferencias.obtenerFavoritos();
      for (final v in videosDirectos) {
        v.esFavorito = favoritos.contains(v.ruta);
      }
    }

    return respuesta.resultado;
  }

  /// Ejecuta el recorrido de disco, conteo de subcarpetas y ordenación natural
  /// fuera del hilo principal para mantener 144Hz limpios al abrir Carpetas.
  static ({
    ResultadoExploracionDirectorio resultado,
    Map<String, ({int carpetas, int videos})> nuevosConteos,
  })
  _explorarDirectorioEnIsolate({
    required String rutaDirectorio,
    required bool mostrarOcultos,
    required CriterioOrdenVideos criterio,
    required Map<String, ({int carpetas, int videos})> cacheConteoExistente,
  }) {
    final dir = Directory(rutaDirectorio);
    final nombreDir = rutaDirectorio.split(Platform.pathSeparator).last;
    final partes = rutaDirectorio.split(Platform.pathSeparator);
    String? rutaPadre;
    if (partes.length > 1) {
      final padre = partes
          .sublist(0, partes.length - 1)
          .join(Platform.pathSeparator);
      if (padre.isNotEmpty) {
        rutaPadre = padre;
      }
    }

    final nuevosConteos = <String, ({int carpetas, int videos})>{};

    if (!dir.existsSync()) {
      return (
        resultado: ResultadoExploracionDirectorio(
          rutaActual: rutaDirectorio,
          nombreActual: nombreDir.isEmpty ? 'Carpeta' : nombreDir,
          rutaPadre: rutaPadre,
          subcarpetas: const [],
          videosDirectos: const [],
        ),
        nuevosConteos: nuevosConteos,
      );
    }

    final subcarpetas = <ModeloCarpetaVideo>[];
    final videosDirectos = <ModeloVideo>[];

    try {
      final entidades = dir.listSync(followLinks: false);
      for (final entidad in entidades) {
        final nombreEntidad = entidad.path.split(Platform.pathSeparator).last;
        if (!mostrarOcultos && nombreEntidad.startsWith('.')) {
          continue;
        }
        final rutaLower = entidad.path.toLowerCase();
        if (rutaLower.endsWith('/android/data') ||
            rutaLower.endsWith('/android/obb')) {
          continue;
        }

        if (entidad is Directory) {
          final conteo =
              cacheConteoExistente[entidad.path] ??
              _obtenerConteoRapidoDirectorioSync(entidad);
          if (!cacheConteoExistente.containsKey(entidad.path)) {
            nuevosConteos[entidad.path] = conteo;
          }

          if (conteo.carpetas > 0 || conteo.videos > 0 || mostrarOcultos) {
            subcarpetas.add(
              ModeloCarpetaVideo(
                ruta: entidad.path,
                nombre: nombreEntidad,
                videos: const [],
                cantidadSubcarpetas: conteo.carpetas,
                cantidadVideosTotal: conteo.videos,
              ),
            );
          }
        } else if (entidad is File) {
          final puntoIndex = nombreEntidad.lastIndexOf('.');
          if (puntoIndex != -1) {
            final ext = nombreEntidad.substring(puntoIndex + 1).toLowerCase();
            if (extensionesSoportadas.contains(ext)) {
              videosDirectos.add(ModeloVideo.desdeArchivo(entidad));
            }
          }
        }
      }
    } catch (_) {}

    OrdenadorVideos.ordenarCarpetas(
      subcarpetas,
      descendente: criterio == CriterioOrdenVideos.nombreDesc,
    );
    OrdenadorVideos.ordenarVideos(videosDirectos, criterio);

    return (
      resultado: ResultadoExploracionDirectorio(
        rutaActual: rutaDirectorio,
        nombreActual: nombreDir.isEmpty ? 'Carpeta Principal' : nombreDir,
        rutaPadre: rutaPadre,
        subcarpetas: subcarpetas,
        videosDirectos: videosDirectos,
      ),
      nuevosConteos: nuevosConteos,
    );
  }

  /// Conteo síncrono rápido destinado exclusivamente al Isolate de exploración.
  static ({int carpetas, int videos}) _obtenerConteoRapidoDirectorioSync(
    Directory dir,
  ) {
    var conteoCarpetas = 0;
    var conteoVideos = 0;

    try {
      for (final ent in dir.listSync(followLinks: false)) {
        final nombre = ent.path.split(Platform.pathSeparator).last;
        if (nombre.startsWith('.')) continue;

        if (ent is Directory) {
          conteoCarpetas++;
        } else if (ent is File) {
          final punto = nombre.lastIndexOf('.');
          if (punto != -1) {
            final ext = nombre.substring(punto + 1).toLowerCase();
            if (extensionesSoportadas.contains(ext)) {
              conteoVideos++;
            }
          }
        }
      }
    } catch (_) {}

    return (carpetas: conteoCarpetas, videos: conteoVideos);
  }

  /// Escanea el almacenamiento ejecutando en paralelo `MediaStore.Video.Media`
  /// (que aporta duraciones reales al instante sin `MediaMetadataRetriever`) y
  /// el recorrido en `Isolate` de disco para no omitir jamás archivos `.mkv`,
  /// `.ts`, `.flv` o recién copiados que Android aún no haya indexado.
  static Future<List<ModeloVideo>> escanearTodosLosVideos() async {
    final datos = await Future.wait<Object?>([
      ServicioPreferencias.obtenerCarpetaRaizPersonalizada(),
      ServicioPreferencias.obtenerCriterioOrdenVideos(),
    ]);
    final rutaPersonalizada = datos[0] as String?;
    final criterio = datos[1] as CriterioOrdenVideos;

    List<ModeloVideo> listaResultado;

    if (Platform.isAndroid) {
      final fuentes = await Future.wait<List<ModeloVideo>>([
        _consultarVideosMediaStore(),
        Isolate.run(
          () => _escanearEnIsolate(
            rutaPersonalizada: rutaPersonalizada,
            criterio: criterio,
          ),
        ),
      ]);
      final desdeMediaStore = fuentes[0];
      final desdeDisco = fuentes[1];

      if (desdeMediaStore.isNotEmpty) {
        final mapa = <String, ModeloVideo>{
          for (final v in desdeMediaStore) v.ruta: v,
        };
        for (final vDisco in desdeDisco) {
          final existente = mapa[vDisco.ruta];
          if (existente == null) {
            mapa[vDisco.ruta] = vDisco;
          } else if (existente.duracionTotalMs <= 0 &&
              vDisco.duracionTotalMs > 0) {
            existente.duracionTotalMs = vDisco.duracionTotalMs;
          }
        }
        listaResultado = mapa.values.toList();
        OrdenadorVideos.ordenarVideos(listaResultado, criterio);
      } else {
        listaResultado = desdeDisco;
      }
    } else {
      listaResultado = await Isolate.run(
        () => _escanearEnIsolate(
          rutaPersonalizada: rutaPersonalizada,
          criterio: criterio,
        ),
      );
    }

    await ServicioPreferencias.enriquecerVideosConProgreso(listaResultado);
    final favoritos = await ServicioPreferencias.obtenerFavoritos();
    for (final v in listaResultado) {
      v.esFavorito = favoritos.contains(v.ruta);
      if (v.duracionTotalMs > 0) {
        ServicioDuracionVideo.registrarDuracionEnMemoria(v, v.duracionTotalMs);
      }
    }

    // Persistir en caché para arranque ultrarrápido (< 50ms)
    await ServicioPreferencias.guardarCacheBiblioteca(listaResultado);

    return listaResultado;
  }

  /// Consulta instantánea a `MediaStore.Video.Media` vía canal nativo Kotlin.
  static Future<List<ModeloVideo>> _consultarVideosMediaStore() async {
    try {
      final crudos = await _canalMetadatos.invokeListMethod<dynamic>(
        'listarVideosMediaStore',
      );
      if (crudos == null || crudos.isEmpty) return const [];

      final modelos = <ModeloVideo>[];
      final vistas = <String>{};
      for (final item in crudos) {
        if (item is! Map) continue;
        final ruta = item['ruta']?.toString();
        if (ruta == null || ruta.isEmpty || !vistas.add(ruta)) continue;

        final partesRuta = ruta.split(Platform.pathSeparator);
        final nombreArchivo = partesRuta.last;
        final puntoIndex = nombreArchivo.lastIndexOf('.');
        final ext = puntoIndex != -1
            ? nombreArchivo.substring(puntoIndex + 1).toLowerCase()
            : '';
        if (ext.isNotEmpty && !extensionesSoportadas.contains(ext)) {
          continue;
        }

        final nombreBase = puntoIndex != -1
            ? nombreArchivo.substring(0, puntoIndex)
            : nombreArchivo;
        final nombreCarpeta = partesRuta.length > 1
            ? partesRuta[partesRuta.length - 2]
            : 'Desconocido';

        final tamanoRaw = item['tamanoBytes'];
        final fechaRaw = item['fechaModMs'];
        final duracionRaw = item['duracionMs'];

        final tamanoBytes = tamanoRaw is num ? tamanoRaw.toInt() : 0;
        final fechaMs = fechaRaw is num ? fechaRaw.toInt() : 0;
        final duracionMs = duracionRaw is num ? duracionRaw.toInt() : 0;

        modelos.add(
          ModeloVideo(
            id: ruta,
            ruta: ruta,
            nombre: nombreArchivo,
            nombreSinExtension: nombreBase,
            tamanoBytes: tamanoBytes,
            fechaModificacion: fechaMs > 0
                ? DateTime.fromMillisecondsSinceEpoch(fechaMs)
                : DateTime.now(),
            carpetaContenedora: nombreCarpeta,
            extension: ext,
            duracionTotalMs: duracionMs > 0 ? duracionMs : 0,
          ),
        );
      }
      return modelos;
    } catch (_) {
      return const [];
    }
  }

  /// Ejecuta el escaneo del sistema de archivos y ordenamiento en un Isolate dedicado.
  static List<ModeloVideo> _escanearEnIsolate({
    required String? rutaPersonalizada,
    required CriterioOrdenVideos criterio,
  }) {
    final rutasVideos = <String>{};
    final directoriosVisitados = <String>{};

    if (rutaPersonalizada != null && rutaPersonalizada.isNotEmpty) {
      final dirPers = Directory(rutaPersonalizada);
      if (dirPers.existsSync()) {
        _explorarDirectorioSync(
          dirPers,
          rutasVideos,
          directoriosVisitados,
          profundidadRestante: 5,
        );
      }
    }

    for (final ruta in carpetasComunesAndroid) {
      final dir = Directory(ruta);
      if (dir.existsSync()) {
        _explorarDirectorioSync(
          dir,
          rutasVideos,
          directoriosVisitados,
          profundidadRestante: 4,
        );
      }
    }

    final raizAlmacenamiento = Directory('/storage/emulated/0');
    if (raizAlmacenamiento.existsSync()) {
      _explorarDirectorioSync(
        raizAlmacenamiento,
        rutasVideos,
        directoriosVisitados,
        profundidadRestante: 2,
      );
    }

    final listaResultado = <ModeloVideo>[
      for (final ruta in rutasVideos) ModeloVideo.desdeArchivo(File(ruta)),
    ];
    OrdenadorVideos.ordenarVideos(listaResultado, criterio);
    return listaResultado;
  }

  /// Recorrido síncrono destinado EXCLUSIVAMENTE al Isolate en segundo plano.
  static void _explorarDirectorioSync(
    Directory dir,
    Set<String> rutasVideos,
    Set<String> directoriosVisitados, {
    required int profundidadRestante,
  }) {
    if (profundidadRestante < 0) return;

    final rutaDirectorio = dir.absolute.path;
    if (!directoriosVisitados.add(rutaDirectorio)) return;

    try {
      final entidades = dir.listSync(followLinks: false);
      for (final entidad in entidades) {
        final nombre = entidad.path.split(Platform.pathSeparator).last;
        final rutaMinusculas = entidad.path.toLowerCase();

        if (nombre.startsWith('.') ||
            rutaMinusculas.endsWith('/android/data') ||
            rutaMinusculas.endsWith('/android/obb')) {
          continue;
        }

        if (entidad is File) {
          final puntoIndex = nombre.lastIndexOf('.');
          if (puntoIndex != -1) {
            final ext = nombre.substring(puntoIndex + 1).toLowerCase();
            if (extensionesSoportadas.contains(ext)) {
              rutasVideos.add(entidad.path);
            }
          }
        } else if (entidad is Directory) {
          _explorarDirectorioSync(
            entidad,
            rutasVideos,
            directoriosVisitados,
            profundidadRestante: profundidadRestante - 1,
          );
        }
      }
    } catch (_) {}
  }

  /// Agrupa videos por carpeta eficientemente y ordena los videos de cada carpeta
  /// con el criterio activo (por defecto orden natural A-Z).
  static List<ModeloCarpetaVideo> agruparVideosPorCarpeta(
    List<ModeloVideo> videos, {
    CriterioOrdenVideos? criterioOrden,
  }) {
    final criterio =
        criterioOrden ?? ServicioPreferencias.criterioOrdenNotifier.value;
    final Map<String, List<ModeloVideo>> mapaCarpetas = {};

    for (final video in videos) {
      final partes = video.ruta.split(Platform.pathSeparator);
      final rutaCarpeta = partes.length > 1
          ? partes.sublist(0, partes.length - 1).join(Platform.pathSeparator)
          : 'Raíz';

      mapaCarpetas.putIfAbsent(rutaCarpeta, () => []).add(video);
    }

    final List<ModeloCarpetaVideo> listaCarpetas = [];
    mapaCarpetas.forEach((ruta, listaVids) {
      OrdenadorVideos.ordenarVideos(listaVids, criterio);
      final nombreCarpeta = ruta.split(Platform.pathSeparator).last;
      listaCarpetas.add(
        ModeloCarpetaVideo(
          ruta: ruta,
          nombre: nombreCarpeta.isEmpty ? 'Videos' : nombreCarpeta,
          videos: listaVids,
          cantidadVideosTotal: listaVids.length,
        ),
      );
    });

    listaCarpetas.sort((a, b) {
      final porCantidad = b.cantidadVideos.compareTo(a.cantidadVideos);
      if (porCantidad != 0) return porCantidad;
      return OrdenadorVideos.compararNatural(a.nombre, b.nombre);
    });
    return listaCarpetas;
  }

  /// Selector manual de video.
  static Future<ModeloVideo?> seleccionarVideoManual() async {
    final resultado = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: extensionesSoportadas.toList(),
    );

    if (resultado != null && resultado.files.single.path != null) {
      final archivo = File(resultado.files.single.path!);
      final video = await ModeloVideo.desdeArchivoAsync(archivo);
      await ServicioPreferencias.enriquecerVideosConProgreso([video]);
      return video;
    }
    return null;
  }

  /// Obtiene los videos en proceso.
  static Future<List<ModeloVideo>> obtenerVideosContinuarViendo(
    List<ModeloVideo> todosLosVideos,
  ) async {
    await ServicioPreferencias.esperarEscriturasPendientes();
    final rutasHistorial = await ServicioPreferencias.obtenerHistorialRutas();
    final Map<String, ModeloVideo> mapaPorRuta = {
      for (final v in todosLosVideos) v.ruta: v,
    };

    final List<ModeloVideo> resultado = [];
    for (final ruta in rutasHistorial) {
      ModeloVideo? video = mapaPorRuta[ruta];
      if (video == null) {
        final archivo = File(ruta);
        if (await archivo.exists()) {
          video = await ModeloVideo.desdeArchivoAsync(archivo);
          await ServicioPreferencias.enriquecerVideosConProgreso([video]);
        }
      }
      if (video != null && video.tieneProgreso) {
        resultado.add(video);
      }
    }

    return resultado;
  }

  /// Busca archivos de subtítulos compañeros en el mismo directorio del video (.srt, .vtt, .ass).
  static Future<List<File>> buscarSubtitulosLocales(String rutaVideo) async {
    final List<File> subtitulos = [];
    try {
      final archivoVideo = File(rutaVideo);
      final dir = archivoVideo.parent;
      if (!await dir.exists()) return subtitulos;

      final nombreBase = archivoVideo.path.split(Platform.pathSeparator).last;
      final punto = nombreBase.lastIndexOf('.');
      final nombreSinExt = punto != -1
          ? nombreBase.substring(0, punto).toLowerCase()
          : nombreBase.toLowerCase();

      final extensionesSub = {'srt', 'vtt', 'ass', 'sub'};

      await for (final entidad in dir.list(followLinks: false)) {
        if (entidad is File) {
          final nombreEnt = entidad.path.split(Platform.pathSeparator).last;
          final puntoSub = nombreEnt.lastIndexOf('.');
          if (puntoSub != -1) {
            final ext = nombreEnt.substring(puntoSub + 1).toLowerCase();
            if (extensionesSub.contains(ext)) {
              final nombreSubSinExt = nombreEnt
                  .substring(0, puntoSub)
                  .toLowerCase();
              // Coincidencia exacta o contiene el nombre base del video
              if (nombreSubSinExt.contains(nombreSinExt) ||
                  nombreSinExt.contains(nombreSubSinExt)) {
                subtitulos.add(entidad);
              }
            }
          }
        }
      }
    } catch (_) {}
    return subtitulos;
  }
}
