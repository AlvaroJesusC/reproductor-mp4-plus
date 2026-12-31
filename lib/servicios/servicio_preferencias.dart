import 'dart:convert';
import 'dart:isolate';
import 'dart:ui' show Color;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constantes/colores_app.dart';
import '../modelos/modelo_aviso_siguiente_video.dart';
import '../modelos/modelo_config_boton_desbloqueo.dart';
import '../modelos/modelo_config_fondo_difuminado.dart';
import '../modelos/modelo_config_glassmorphism.dart';
import '../modelos/modelo_config_pistas_video.dart';
import '../modelos/modelo_estilo_subtitulos.dart';
import '../modelos/modelo_opciones_reproduccion.dart';
import '../modelos/modelo_orden_videos.dart';
import '../modelos/modelo_paleta_acento.dart';
import '../modelos/modelo_video.dart';

/// Servicio optimizado de almacenamiento local de preferencias y progreso de reproducción con caché de instancia.
class ServicioPreferencias {
  static const String _prefClaveHistorial = 'historial_videos_reproducidos_v1';
  static const String _prefClavePrefVelocidad =
      'preferencia_velocidad_reproduccion';
  static const String _prefClavePrefAspecto = 'preferencia_modo_aspecto';
  static const String _prefClaveCarpetaRaiz = 'carpeta_raiz_personalizada_v1';

  // Caché de la instancia de SharedPreferences para evitar llamadas repetidas a disco
  static SharedPreferences? _instanciaPrefs;

  // Cola secuencial de escrituras de progreso para evitar carreras lectura/escritura.
  static Future<void>? _ultimaEscrituraProgreso;

  // Caché en RAM + cola secuencial para configuración de pistas (audio/subtítulos) por video.
  static Map<String, ConfiguracionPistasVideo>? _cachePistasVideos;
  static Future<void>? _ultimaEscrituraPistas;

  /// Notificador reactivo de cambios en el progreso/completado de videos.
  static final ValueNotifier<int> versionProgreso = ValueNotifier<int>(0);

  /// Notifica a la interfaz que el progreso de algún video fue actualizado.
  static void notificarCambioProgreso() {
    versionProgreso.value++;
  }

  /// Espera a que terminen todas las escrituras de progreso/completado/pistas en curso.
  static Future<void> esperarEscriturasPendientes() async {
    final pendienteProgreso = _ultimaEscrituraProgreso;
    final pendientePistas = _ultimaEscrituraPistas;
    if (pendienteProgreso != null) {
      try {
        await pendienteProgreso;
      } catch (_) {}
    }
    if (pendientePistas != null) {
      try {
        await pendientePistas;
      } catch (_) {}
    }
  }

  static Future<T> _encolarEscrituraProgreso<T>(
    Future<T> Function() operacion,
  ) {
    final previa = _ultimaEscrituraProgreso;
    final siguiente = previa == null
        ? operacion()
        : previa.catchError((_) {}).then((_) => operacion());
    late final Future<void> marcador;
    marcador = siguiente.then((_) {}, onError: (_) {}).whenComplete(() {
      if (identical(_ultimaEscrituraProgreso, marcador)) {
        _ultimaEscrituraProgreso = null;
      }
    });
    _ultimaEscrituraProgreso = marcador;
    return siguiente;
  }

  static Set<String> _leerCompletadosDesdePrefs(SharedPreferences prefs) {
    final jsonStr = prefs.getString(_prefClaveCompletados);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final dec = jsonDecode(jsonStr);
        if (dec is List) {
          return dec.map((e) => e.toString()).toSet();
        }
      } catch (_) {}
    }
    return <String>{};
  }

  @visibleForTesting
  static void reiniciarInstanciaParaPruebas() {
    _instanciaPrefs = null;
    _ultimaEscrituraProgreso = null;
    _cachePistasVideos = null;
    _ultimaEscrituraPistas = null;
    criterioOrdenNotifier.value = CriterioOrdenVideos.nombreAsc;
    opacidadPanelesNotifier.value = opacidadPanelesPorDefecto;
    carruselMasVideosNotifier.value = false;
    estilizadoSubtitulosNotifier.value = true;
    estiloSubtitulosNotifier.value = EstiloSubtitulos.porDefecto;
    modoNocheAudioNotifier.value = false;
    controlesEnLineaPanelNotifier.value = true;
    badgesEstadoHudNotifier.value = true;
    horaYBateriaHudNotifier.value = true;
    busquedaFinaScrubberNotifier.value = true;
    mostrarTiempoRestanteNotifier.value = true;
    mostrarCapituloEnBarraNotifier.value = true;
    barraIndiceAlfabeticoNotifier.value = true;
    estiloControlesReproductorNotifier.value =
        EstiloControlesReproductor.estandar;
    ColoresApp.establecerPaleta(PaletaAcentoApp.porDefecto);
    paletaAcentoNotifier.value = PaletaAcentoApp.porDefecto;
    configAvisoSiguienteNotifier.value = ConfigAvisoSiguienteVideo.porDefecto;
    configFondoDifuminadoNotifier.value = ConfigFondoDifuminado.porDefecto;
    configGlassmorphismNotifier.value = ConfigGlassmorphism.porDefecto;
    configBotonDesbloqueoNotifier.value = ConfigBotonDesbloqueo.porDefecto;
    tamanoMiniReproductorNotifier.value = TamanoMiniReproductor.porDefecto;
  }

  static Future<SharedPreferences> _obtenerInstancia() async {
    _instanciaPrefs ??= await SharedPreferences.getInstance();
    return _instanciaPrefs!;
  }

  /// Guarda la posición actual de reproducción y la duración de un video.
  static Future<void> guardarProgresoVideo({
    required String rutaVideo,
    required int posicionMs,
    required int duracionTotalMs,
  }) {
    return _encolarEscrituraProgreso(() async {
      final prefs = await _obtenerInstancia();
      final completados = _leerCompletadosDesdePrefs(prefs);
      if (completados.contains(rutaVideo)) {
        completados.remove(rutaVideo);
        await prefs.setString(
          _prefClaveCompletados,
          jsonEncode(completados.toList()),
        );
      }

      final operaciones = <Future<bool>>[
        prefs.setInt('pos_$rutaVideo', posicionMs),
        prefs.setInt('fecha_$rutaVideo', DateTime.now().millisecondsSinceEpoch),
      ];
      // Nunca sobreescribir una duración válida conocida con 0.
      if (duracionTotalMs > 0) {
        operaciones.add(prefs.setInt('dur_$rutaVideo', duracionTotalMs));
      }
      await Future.wait(operaciones);

      // Esperar el historial evita que la pantalla de recientes lea datos antiguos.
      await _agregarAlHistorial(rutaVideo, prefs);
      notificarCambioProgreso();
    });
  }

  /// Obtiene la posición guardada de un video en milisegundos (0 si no existe).
  static Future<int> obtenerPosicionGuardada(String rutaVideo) async {
    if (_ultimaEscrituraProgreso != null) {
      await esperarEscriturasPendientes();
    }
    final prefs = await _obtenerInstancia();
    return prefs.getInt('pos_$rutaVideo') ?? 0;
  }

  /// Obtiene la duración guardada de un video en milisegundos.
  static Future<int> obtenerDuracionGuardada(String rutaVideo) async {
    if (_ultimaEscrituraProgreso != null) {
      await esperarEscriturasPendientes();
    }
    final prefs = await _obtenerInstancia();
    return prefs.getInt('dur_$rutaVideo') ?? 0;
  }

  /// Guarda la duración total conocida de un video en milisegundos.
  static Future<void> guardarDuracionVideo(
    String rutaVideo,
    int duracionTotalMs,
  ) async {
    if (duracionTotalMs <= 0) return;
    final prefs = await _obtenerInstancia();
    await prefs.setInt('dur_$rutaVideo', duracionTotalMs);
  }

  /// Guarda en lote duraciones descubiertas para evitar re-leer metadatos.
  static Future<void> guardarDuracionesEnLote(
    Map<String, int> duracionesMs,
  ) async {
    if (duracionesMs.isEmpty) return;
    final prefs = await _obtenerInstancia();
    for (final entry in duracionesMs.entries) {
      if (entry.value > 0 && (prefs.getInt('dur_${entry.key}') ?? 0) <= 0) {
        await prefs.setInt('dur_${entry.key}', entry.value);
      }
    }
  }

  /// Borra el progreso guardado de un video específico sin perder su duración conocida.
  static Future<void> borrarProgresoVideo(String rutaVideo) {
    return _encolarEscrituraProgreso(() async {
      final prefs = await _obtenerInstancia();
      final completados = _leerCompletadosDesdePrefs(prefs);
      if (completados.contains(rutaVideo)) {
        completados.remove(rutaVideo);
        await prefs.setString(
          _prefClaveCompletados,
          jsonEncode(completados.toList()),
        );
      }
      await Future.wait([
        prefs.remove('pos_$rutaVideo'),
        prefs.remove('fecha_$rutaVideo'),
      ]);
      notificarCambioProgreso();
    });
  }

  /// Agrega una ruta de video a la lista de videos recientes.
  static Future<void> _agregarAlHistorial(
    String rutaVideo,
    SharedPreferences prefs,
  ) async {
    final jsonStr = prefs.getString(_prefClaveHistorial);
    List<String> rutas = [];
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final dec = jsonDecode(jsonStr);
        if (dec is List) {
          rutas = dec.map((e) => e.toString()).toList();
        }
      } catch (_) {}
    }

    rutas.remove(rutaVideo);
    rutas.insert(0, rutaVideo);

    if (rutas.length > 50) {
      rutas = rutas.sublist(0, 50);
    }

    await prefs.setString(_prefClaveHistorial, jsonEncode(rutas));
  }

  /// Obtiene la lista de rutas de videos en el historial de recientes.
  static Future<List<String>> obtenerHistorialRutas() async {
    if (_ultimaEscrituraProgreso != null) {
      await esperarEscriturasPendientes();
    }
    final prefs = await _obtenerInstancia();
    final jsonStr = prefs.getString(_prefClaveHistorial);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final dec = jsonDecode(jsonStr);
        if (dec is List) {
          return dec.map((e) => e.toString()).toList();
        }
      } catch (_) {}
    }
    return [];
  }

  /// Carga el progreso guardado para una lista de modelos de video de forma rápida en memoria.
  static Future<void> enriquecerVideosConProgreso(
    List<ModeloVideo> videos,
  ) async {
    if (videos.isEmpty) return;
    if (_ultimaEscrituraProgreso != null) {
      await esperarEscriturasPendientes();
    }
    final prefs = await _obtenerInstancia();
    final completados = _leerCompletadosDesdePrefs(prefs);
    final favoritos = await obtenerFavoritos();

    for (final video in videos) {
      video.estaCompletado = completados.contains(video.ruta);
      video.esFavorito = favoritos.contains(video.ruta);

      if (video.estaCompletado) {
        video.posicionGuardadaMs = 0;
      } else {
        video.posicionGuardadaMs = prefs.getInt('pos_${video.ruta}') ?? 0;
      }
      final dur = prefs.getInt('dur_${video.ruta}');
      if (dur != null && dur > 0) {
        video.duracionTotalMs = dur;
      }
    }
  }

  /// Guarda la última velocidad de reproducción elegida por el usuario.
  static Future<void> guardarVelocidadPreferida(double velocidad) async {
    final prefs = await _obtenerInstancia();
    await prefs.setDouble(_prefClavePrefVelocidad, velocidad);
  }

  /// Obtiene la velocidad de reproducción preferida (por defecto 1.0).
  static Future<double> obtenerVelocidadPreferida() async {
    final prefs = await _obtenerInstancia();
    return prefs.getDouble(_prefClavePrefVelocidad) ?? 1.0;
  }

  /// Guarda el modo de relación de aspecto preferido.
  static Future<void> guardarAspectoPreferido(String aspecto) async {
    final prefs = await _obtenerInstancia();
    await prefs.setString(_prefClavePrefAspecto, aspecto);
  }

  /// Obtiene el modo de relación de aspecto preferido.
  static Future<String> obtenerAspectoPreferido() async {
    final prefs = await _obtenerInstancia();
    return prefs.getString(_prefClavePrefAspecto) ?? '';
  }

  /// Guarda la ruta de la carpeta raíz personalizada elegida por el usuario.
  static Future<void> guardarCarpetaRaizPersonalizada(String ruta) async {
    final prefs = await _obtenerInstancia();
    await prefs.setString(_prefClaveCarpetaRaiz, ruta);
  }

  /// Obtiene la ruta de la carpeta raíz personalizada (null si no se ha configurado).
  static Future<String?> obtenerCarpetaRaizPersonalizada() async {
    final prefs = await _obtenerInstancia();
    return prefs.getString(_prefClaveCarpetaRaiz);
  }

  /// Borra la ruta de carpeta raíz personalizada para volver al escaneo general.
  static Future<void> borrarCarpetaRaizPersonalizada() async {
    final prefs = await _obtenerInstancia();
    await prefs.remove(_prefClaveCarpetaRaiz);
  }

  /// Migra el progreso, duración, historial, favoritos y estado completado de
  /// un video cuando es renombrado o movido (cortar y pegar) a otra ruta.
  static Future<void> migrarRutaVideo(
    String rutaAnterior,
    String rutaNueva,
  ) {
    if (rutaAnterior == rutaNueva) return Future<void>.value();
    return _encolarEscrituraProgreso(() async {
      final prefs = await _obtenerInstancia();

      final pos = prefs.getInt('pos_$rutaAnterior');
      final dur = prefs.getInt('dur_$rutaAnterior');
      final fecha = prefs.getInt('fecha_$rutaAnterior');

      if (pos != null) {
        await prefs.setInt('pos_$rutaNueva', pos);
        await prefs.remove('pos_$rutaAnterior');
      }
      if (dur != null && dur > 0) {
        await prefs.setInt('dur_$rutaNueva', dur);
        await prefs.remove('dur_$rutaAnterior');
      }
      if (fecha != null) {
        await prefs.setInt('fecha_$rutaNueva', fecha);
        await prefs.remove('fecha_$rutaAnterior');
      }

      // Actualizar favoritos
      final favStr = prefs.getString(_prefClaveFavoritos);
      if (favStr != null && favStr.isNotEmpty) {
        try {
          final lista = (jsonDecode(favStr) as List)
              .map((e) => e.toString())
              .toSet();
          if (lista.remove(rutaAnterior)) {
            lista.add(rutaNueva);
            await prefs.setString(_prefClaveFavoritos, jsonEncode(lista.toList()));
          }
        } catch (_) {}
      }

      // Actualizar completados
      final completados = _leerCompletadosDesdePrefs(prefs);
      if (completados.remove(rutaAnterior)) {
        completados.add(rutaNueva);
        await prefs.setString(
          _prefClaveCompletados,
          jsonEncode(completados.toList()),
        );
      }

      // Actualizar historial de recientes preservando el orden
      final histStr = prefs.getString(_prefClaveHistorial);
      if (histStr != null && histStr.isNotEmpty) {
        try {
          final lista = (jsonDecode(histStr) as List)
              .map((e) => e.toString())
              .toList();
          var cambio = false;
          for (var i = 0; i < lista.length; i++) {
            if (lista[i] == rutaAnterior) {
              lista[i] = rutaNueva;
              cambio = true;
            }
          }
          if (cambio) {
            await prefs.setString(_prefClaveHistorial, jsonEncode(lista));
          }
        } catch (_) {}
      }

      // Migrar caché de pistas de audio y subtítulos
      final cachePistas = _cargarCachePistasDesdePrefs(prefs);
      final configAnterior = cachePistas.remove(rutaAnterior);
      if (configAnterior != null) {
        cachePistas[rutaNueva] = configAnterior;
        await _persistirCachePistasEnPrefs(prefs, cachePistas);
      }

      notificarCambioProgreso();
    });
  }

  /// Migra en bloque todas las rutas guardadas bajo [rutaCarpetaAnterior]
  /// cuando una carpeta es renombrada a [rutaCarpetaNueva].
  static Future<void> migrarPrefijoCarpeta(
    String rutaCarpetaAnterior,
    String rutaCarpetaNueva,
  ) {
    if (rutaCarpetaAnterior == rutaCarpetaNueva) return Future<void>.value();
    return _encolarEscrituraProgreso(() async {
      final prefs = await _obtenerInstancia();
      final sep = rutaCarpetaAnterior.contains('\\') ? '\\' : '/';
      final prefijoAnt = rutaCarpetaAnterior.endsWith(sep)
          ? rutaCarpetaAnterior
          : '$rutaCarpetaAnterior$sep';
      final prefijoNuevo = rutaCarpetaNueva.endsWith(sep)
          ? rutaCarpetaNueva
          : '$rutaCarpetaNueva$sep';

      String reemplazarRuta(String ruta) {
        if (ruta == rutaCarpetaAnterior) return rutaCarpetaNueva;
        if (ruta.startsWith(prefijoAnt)) {
          return '$prefijoNuevo${ruta.substring(prefijoAnt.length)}';
        }
        return ruta;
      }

      // Migrar claves individuales pos_, dur_, fecha_
      final claves = prefs.getKeys().toList(growable: false);
      for (final clave in claves) {
        for (final pref in const ['pos_', 'dur_', 'fecha_']) {
          if (!clave.startsWith(pref)) continue;
          final rutaOriginal = clave.substring(pref.length);
          final rutaActualizada = reemplazarRuta(rutaOriginal);
          if (rutaActualizada != rutaOriginal) {
            final valor = prefs.getInt(clave);
            if (valor != null) {
              await prefs.setInt('$pref$rutaActualizada', valor);
            }
            await prefs.remove(clave);
          }
        }
      }

      // Migrar favoritos
      final favStr = prefs.getString(_prefClaveFavoritos);
      if (favStr != null && favStr.isNotEmpty) {
        try {
          final original = (jsonDecode(favStr) as List)
              .map((e) => e.toString())
              .toList();
          final migrados = original.map(reemplazarRuta).toSet().toList();
          await prefs.setString(_prefClaveFavoritos, jsonEncode(migrados));
        } catch (_) {}
      }

      // Migrar completados
      final completados = _leerCompletadosDesdePrefs(prefs);
      if (completados.isNotEmpty) {
        final migrados = completados.map(reemplazarRuta).toSet().toList();
        await prefs.setString(_prefClaveCompletados, jsonEncode(migrados));
      }

      // Migrar historial
      final histStr = prefs.getString(_prefClaveHistorial);
      if (histStr != null && histStr.isNotEmpty) {
        try {
          final original = (jsonDecode(histStr) as List)
              .map((e) => e.toString())
              .toList();
          final migrados = original.map(reemplazarRuta).toList();
          await prefs.setString(_prefClaveHistorial, jsonEncode(migrados));
        } catch (_) {}
      }

      // Migrar carpeta raíz personalizada si estaba dentro o era la carpeta renombrada
      final raizGuardada = prefs.getString(_prefClaveCarpetaRaiz);
      if (raizGuardada != null && raizGuardada.isNotEmpty) {
        final nuevaRaiz = reemplazarRuta(raizGuardada);
        if (nuevaRaiz != raizGuardada) {
          await prefs.setString(_prefClaveCarpetaRaiz, nuevaRaiz);
        }
      }

      // Migrar caché de pistas de audio y subtítulos (ruta de video y subtítulos externos en la carpeta)
      final cachePistas = _cargarCachePistasDesdePrefs(prefs);
      if (cachePistas.isNotEmpty) {
        final mapaMigrado = <String, ConfiguracionPistasVideo>{};
        var huboCambioPistas = false;
        for (final entrada in cachePistas.entries) {
          final rutaActualizada = reemplazarRuta(entrada.key);
          var config = entrada.value;
          if (rutaActualizada != entrada.key) {
            huboCambioPistas = true;
          }
          final rutaSubExt = config.subtituloRutaExterna;
          if (rutaSubExt != null && rutaSubExt.isNotEmpty) {
            final rutaSubNueva = reemplazarRuta(rutaSubExt);
            if (rutaSubNueva != rutaSubExt) {
              config = config.copiarCon(subtituloRutaExterna: rutaSubNueva);
              huboCambioPistas = true;
            }
          }
          mapaMigrado[rutaActualizada] = config;
        }
        if (huboCambioPistas) {
          _cachePistasVideos = mapaMigrado;
          await _persistirCachePistasEnPrefs(prefs, mapaMigrado);
        }
      }

      notificarCambioProgreso();
    });
  }

  // ===================== SISTEMA DE FAVORITOS =====================
  static const String _prefClaveFavoritos = 'videos_favoritos_v1';

  /// Obtiene el conjunto de rutas de videos favoritos.
  static Future<Set<String>> obtenerFavoritos() async {
    final prefs = await _obtenerInstancia();
    final jsonStr = prefs.getString(_prefClaveFavoritos);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final dec = jsonDecode(jsonStr);
        if (dec is List) {
          return dec.map((e) => e.toString()).toSet();
        }
      } catch (_) {}
    }
    return <String>{};
  }

  /// Alterna el estado de favorito de un video y retorna el nuevo estado.
  static Future<bool> alternarFavorito(String rutaVideo) async {
    final prefs = await _obtenerInstancia();
    final favoritos = await obtenerFavoritos();
    final nuevoEstado = !favoritos.contains(rutaVideo);
    if (nuevoEstado) {
      favoritos.add(rutaVideo);
    } else {
      favoritos.remove(rutaVideo);
    }
    await prefs.setString(_prefClaveFavoritos, jsonEncode(favoritos.toList()));
    return nuevoEstado;
  }

  /// Verifica si un video es favorito.
  static Future<bool> esFavorito(String rutaVideo) async {
    final favoritos = await obtenerFavoritos();
    return favoritos.contains(rutaVideo);
  }

  // ===================== SISTEMA DE COMPLETADOS / VISTOS =====================
  static const String _prefClaveCompletados = 'videos_completados_v1';

  /// Obtiene el conjunto de rutas de videos completados (vistos en su totalidad).
  static Future<Set<String>> obtenerCompletados() async {
    if (_ultimaEscrituraProgreso != null) {
      await esperarEscriturasPendientes();
    }
    final prefs = await _obtenerInstancia();
    return _leerCompletadosDesdePrefs(prefs);
  }

  /// Marca un video como completado (o no completado) y limpia su posición guardada.
  /// Cuando pasa a estado completado/visto (`completado == true`), también
  /// elimina la caché de pistas de audio y subtítulos de ese video.
  static Future<void> marcarVideoCompletado(
    String rutaVideo, {
    int? duracionTotalMs,
    bool completado = true,
  }) {
    final eliminadoEnRam =
        completado && (_cachePistasVideos?.remove(rutaVideo) != null);
    return _encolarEscrituraProgreso(() async {
      final prefs = await _obtenerInstancia();
      final completados = _leerCompletadosDesdePrefs(prefs);
      if (completado) {
        completados.add(rutaVideo);
        await prefs.remove('pos_$rutaVideo');
        if (duracionTotalMs != null && duracionTotalMs > 0) {
          await prefs.setInt('dur_$rutaVideo', duracionTotalMs);
        }
        await _encolarEscrituraPistas(() async {
          final cachePistas = _cargarCachePistasDesdePrefs(prefs);
          final eliminadoEnDisco = cachePistas.remove(rutaVideo) != null;
          if (eliminadoEnRam || eliminadoEnDisco) {
            await _persistirCachePistasEnPrefs(prefs, cachePistas);
          }
        });
      } else {
        completados.remove(rutaVideo);
        await prefs.remove('pos_$rutaVideo');
      }
      await prefs.setString(
        _prefClaveCompletados,
        jsonEncode(completados.toList()),
      );
      notificarCambioProgreso();
    });
  }

  /// Verifica si un video ha sido completado.
  static Future<bool> esVideoCompletado(String rutaVideo) async {
    final completados = await obtenerCompletados();
    return completados.contains(rutaVideo);
  }

  /// Alterna el estado de completado de un video y retorna el nuevo estado.
  static Future<bool> alternarCompletado(
    String rutaVideo, {
    int? duracionTotalMs,
  }) async {
    final completados = await obtenerCompletados();
    final nuevoEstado = !completados.contains(rutaVideo);
    await marcarVideoCompletado(
      rutaVideo,
      duracionTotalMs: duracionTotalMs,
      completado: nuevoEstado,
    );
    return nuevoEstado;
  }

  // ===================== CACHÉ INSTANTÁNEA DE BIBLIOTECA (< 50ms) =====================
  static const String _prefClaveCacheBiblioteca = 'cache_biblioteca_videos_v1';

  /// Guarda en disco la lista de videos escaneados para arranque instantáneo,
  /// serializando JSON fuera del hilo de UI cuando la biblioteca es extensa.
  static Future<void> guardarCacheBiblioteca(List<ModeloVideo> videos) async {
    if (videos.isEmpty) return;
    try {
      final prefs = await _obtenerInstancia();
      final String payload;
      if (videos.length > 40) {
        final copia = List<ModeloVideo>.from(videos);
        payload = await Isolate.run(
          () => jsonEncode(copia.map((v) => v.aMapa()).toList()),
        );
      } else {
        payload = jsonEncode(videos.map((v) => v.aMapa()).toList());
      }
      await prefs.setString(_prefClaveCacheBiblioteca, payload);
    } catch (_) {}
  }

  /// Obtiene de forma instantánea la biblioteca guardada previamente,
  /// decodificando JSON en un Isolate secundario cuando supera 16 KB.
  static Future<List<ModeloVideo>> obtenerCacheBiblioteca() async {
    try {
      if (_ultimaEscrituraProgreso != null) {
        await esperarEscriturasPendientes();
      }
      final prefs = await _obtenerInstancia();
      final jsonStr = prefs.getString(_prefClaveCacheBiblioteca);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final List<ModeloVideo> videos;
        if (jsonStr.length > 16384) {
          videos = await Isolate.run(() => _decodificarCacheVideos(jsonStr));
        } else {
          videos = _decodificarCacheVideos(jsonStr);
        }
        if (videos.isNotEmpty) {
          final favoritos = await obtenerFavoritos();
          final completados = _leerCompletadosDesdePrefs(prefs);
          for (final video in videos) {
            video.esFavorito = favoritos.contains(video.ruta);
            video.estaCompletado = completados.contains(video.ruta);
            if (video.estaCompletado) {
              video.posicionGuardadaMs = 0;
            } else {
              video.posicionGuardadaMs = prefs.getInt('pos_${video.ruta}') ?? 0;
            }
            final dur = prefs.getInt('dur_${video.ruta}');
            if (dur != null && dur > 0) {
              video.duracionTotalMs = dur;
            }
          }
          return videos;
        }
      }
    } catch (_) {}
    return [];
  }

  static List<ModeloVideo> _decodificarCacheVideos(String jsonStr) {
    final dec = jsonDecode(jsonStr);
    if (dec is! List) return const [];
    return dec
        .map((item) => ModeloVideo.desdeMapa(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  // ===================== MODO DE VISTA (LISTA / CUADRÍCULA) =====================
  static const String _prefClaveModoCuadricula = 'modo_vista_cuadricula_v1';

  /// Guarda la preferencia de vista (true = cuadrícula, false = lista compacta).
  static Future<void> guardarModoVistaCuadricula(bool esCuadricula) async {
    final prefs = await _obtenerInstancia();
    await prefs.setBool(_prefClaveModoCuadricula, esCuadricula);
  }

  /// Obtiene la preferencia de vista (por defecto false = lista compacta).
  static Future<bool> obtenerModoVistaCuadricula() async {
    final prefs = await _obtenerInstancia();
    return prefs.getBool(_prefClaveModoCuadricula) ?? false;
  }

  // ===================== SINCRONIZACIÓN DE SUBTÍTULOS Y AUDIO =====================
  static const String _prefClaveDesfaseSubtitulos =
      'desfase_subtitulos_segundos';
  static const String _prefClaveDesfaseAudio = 'desfase_audio_segundos';

  static Future<void> guardarDesfaseSubtitulos(double segundos) async {
    final prefs = await _obtenerInstancia();
    await prefs.setDouble(_prefClaveDesfaseSubtitulos, segundos);
  }

  static Future<double> obtenerDesfaseSubtitulos() async {
    final prefs = await _obtenerInstancia();
    return prefs.getDouble(_prefClaveDesfaseSubtitulos) ?? 0.0;
  }

  static Future<void> guardarDesfaseAudio(double segundos) async {
    final prefs = await _obtenerInstancia();
    await prefs.setDouble(_prefClaveDesfaseAudio, segundos);
  }

  static Future<double> obtenerDesfaseAudio() async {
    final prefs = await _obtenerInstancia();
    return prefs.getDouble(_prefClaveDesfaseAudio) ?? 0.0;
  }

  // ===================== REPRODUCCIÓN AUTOMÁTICA (AUTOPLAY SIGUIENTE VIDEO) =====================
  static const String _prefClaveReproduccionAutomatica =
      'reproduccion_automatica_v1';

  /// Guarda la preferencia de reproducción automática del siguiente video (por defecto true).
  static Future<void> guardarReproduccionAutomatica(bool activa) async {
    final prefs = await _obtenerInstancia();
    await prefs.setBool(_prefClaveReproduccionAutomatica, activa);
  }

  /// Obtiene si la reproducción automática está activa (true por defecto).
  static Future<bool> obtenerReproduccionAutomatica() async {
    final prefs = await _obtenerInstancia();
    return prefs.getBool(_prefClaveReproduccionAutomatica) ?? true;
  }

  // ===================== ORDEN PREDETERMINADO DE VIDEOS =====================
  static const String _prefClaveCriterioOrden = 'criterio_orden_videos_v1';

  /// Notificador reactivo del criterio de ordenación activo para mantener
  /// sincronizadas todas las pestañas y el reproductor en tiempo real.
  static final ValueNotifier<CriterioOrdenVideos> criterioOrdenNotifier =
      ValueNotifier<CriterioOrdenVideos>(CriterioOrdenVideos.nombreAsc);

  /// Guarda el criterio de ordenación predeterminado y notifica a las vistas.
  static Future<void> guardarCriterioOrdenVideos(
    CriterioOrdenVideos criterio,
  ) async {
    criterioOrdenNotifier.value = criterio;
    final prefs = await _obtenerInstancia();
    await prefs.setString(_prefClaveCriterioOrden, criterio.clave);
  }

  /// Obtiene el criterio de ordenación predeterminado (por defecto orden
  /// natural A-Z: E1, E2, E10...).
  static Future<CriterioOrdenVideos> obtenerCriterioOrdenVideos() async {
    final prefs = await _obtenerInstancia();
    final criterio = CriterioOrdenVideos.desdeClave(
      prefs.getString(_prefClaveCriterioOrden),
    );
    if (criterioOrdenNotifier.value != criterio) {
      criterioOrdenNotifier.value = criterio;
    }
    return criterio;
  }

  // ===================== OPACIDAD DE PANELES DEL REPRODUCTOR =====================
  static const String _prefClaveOpacidadPaneles =
      'opacidad_paneles_reproductor_v1';

  /// Límite mínimo de opacidad (15%) para mantener legibilidad básica sobre video.
  static const double opacidadPanelesMin = 0.15;

  /// Límite máximo de opacidad (95%) para alto contraste OLED.
  static const double opacidadPanelesMax = 0.95;

  /// Opacidad predeterminada (65%): buena legibilidad dejando ver el video detrás.
  static const double opacidadPanelesPorDefecto = 0.65;

  /// Color base Obsidian sin canal alfa para los paneles flotantes del reproductor.
  static const Color colorBasePanelObsidian = Color(0xFF0A0E17);

  /// Notificador reactivo de la opacidad del fondo de los paneles del reproductor.
  static final ValueNotifier<double> opacidadPanelesNotifier =
      ValueNotifier<double>(opacidadPanelesPorDefecto);

  /// Normaliza cualquier valor al rango permitido `[opacidadPanelesMin, opacidadPanelesMax]`.
  static double normalizarOpacidadPaneles(double opacidad) {
    if (opacidad.isNaN || opacidad.isInfinite) {
      return opacidadPanelesPorDefecto;
    }
    return opacidad.clamp(opacidadPanelesMin, opacidadPanelesMax).toDouble();
  }

  /// Devuelve el color de fondo Obsidian aplicando la opacidad calibrada actual.
  static Color colorFondoPanelReproductor([double? opacidad]) {
    final alfa = normalizarOpacidadPaneles(
      opacidad ?? opacidadPanelesNotifier.value,
    );
    return colorBasePanelObsidian.withValues(alpha: alfa);
  }

  /// Guarda la opacidad calibrada de los paneles del reproductor y notifica en vivo.
  static Future<void> guardarOpacidadPaneles(double opacidad) async {
    final normalizada = normalizarOpacidadPaneles(opacidad);
    opacidadPanelesNotifier.value = normalizada;
    final prefs = await _obtenerInstancia();
    await prefs.setDouble(_prefClaveOpacidadPaneles, normalizada);
  }

  /// Carga desde disco la opacidad calibrada de los paneles del reproductor.
  static Future<double> obtenerOpacidadPaneles() async {
    final prefs = await _obtenerInstancia();
    final guardada = prefs.getDouble(_prefClaveOpacidadPaneles);
    final valor = guardada != null
        ? normalizarOpacidadPaneles(guardada)
        : opacidadPanelesPorDefecto;
    if ((opacidadPanelesNotifier.value - valor).abs() > 0.0001) {
      opacidadPanelesNotifier.value = valor;
    }
    return valor;
  }

  // ===================== AMPLIFICADOR DE AUDIO (BOOST >100%) =====================
  static const String _prefClaveBoostAudioGesto =
      'amplificador_audio_boost_gesto_v1';

  /// Guarda si el gesto vertical de volumen puede superar el 100% hasta 200%.
  static Future<void> guardarBoostAudioEnGesto(bool habilitado) async {
    final prefs = await _obtenerInstancia();
    await prefs.setBool(_prefClaveBoostAudioGesto, habilitado);
  }

  /// Obtiene si el gesto de volumen permite activar el amplificador (true por defecto).
  static Future<bool> obtenerBoostAudioEnGesto() async {
    final prefs = await _obtenerInstancia();
    return prefs.getBool(_prefClaveBoostAudioGesto) ?? true;
  }

  // ===================== CARRUSEL "MÁS VIDEOS" EN REPRODUCTOR =====================
  static const String _prefClaveCarruselMasVideos =
      'carrusel_mas_videos_activo_v1';

  /// Notificador reactivo para activar/desactivar el carrusel compacto "Más videos"
  /// en el reproductor (desactivado por defecto para que sea estrictamente opcional).
  static final ValueNotifier<bool> carruselMasVideosNotifier =
      ValueNotifier<bool>(false);

  /// Guarda si el carrusel "Más videos" (gesto desde abajo + botón) está activado.
  static Future<void> guardarCarruselMasVideos(bool activo) async {
    carruselMasVideosNotifier.value = activo;
    final prefs = await _obtenerInstancia();
    await prefs.setBool(_prefClaveCarruselMasVideos, activo);
  }

  /// Carga desde disco si el carrusel "Más videos" está activado (false por defecto).
  static Future<bool> obtenerCarruselMasVideos() async {
    final prefs = await _obtenerInstancia();
    final activo = prefs.getBool(_prefClaveCarruselMasVideos) ?? false;
    if (carruselMasVideosNotifier.value != activo) {
      carruselMasVideosNotifier.value = activo;
    }
    return activo;
  }

  // ===================== ESTILIZADO DE SUBTÍTULOS EN VIVO =====================
  static const String _prefClaveEstilizadoSubtitulos =
      'estilizado_subtitulos_activo_v1';
  static const String _prefClaveEstiloSubtitulosDatos =
      'estilo_subtitulos_datos_v1';

  static final ValueNotifier<bool> estilizadoSubtitulosNotifier =
      ValueNotifier<bool>(true);

  static final ValueNotifier<EstiloSubtitulos> estiloSubtitulosNotifier =
      ValueNotifier<EstiloSubtitulos>(EstiloSubtitulos.porDefecto);

  static Future<void> guardarEstilizadoSubtitulos(bool activo) async {
    estilizadoSubtitulosNotifier.value = activo;
    final prefs = await _obtenerInstancia();
    await prefs.setBool(_prefClaveEstilizadoSubtitulos, activo);
  }

  static Future<bool> obtenerEstilizadoSubtitulos() async {
    final prefs = await _obtenerInstancia();
    final activo = prefs.getBool(_prefClaveEstilizadoSubtitulos) ?? true;
    if (estilizadoSubtitulosNotifier.value != activo) {
      estilizadoSubtitulosNotifier.value = activo;
    }
    return activo;
  }

  static Future<void> guardarEstiloSubtitulos(EstiloSubtitulos estilo) async {
    final norm = estilo.normalizar();
    estiloSubtitulosNotifier.value = norm;
    final prefs = await _obtenerInstancia();
    await prefs.setString(_prefClaveEstiloSubtitulosDatos, norm.aJson());
  }

  static Future<EstiloSubtitulos> obtenerEstiloSubtitulos() async {
    final prefs = await _obtenerInstancia();
    final estilo = EstiloSubtitulos.desdeJson(
      prefs.getString(_prefClaveEstiloSubtitulosDatos),
    );
    if (estiloSubtitulosNotifier.value != estilo) {
      estiloSubtitulosNotifier.value = estilo;
    }
    return estilo;
  }

  // ===================== MODO NOCHE DE AUDIO (DYNAUDNORM) =====================
  static const String _prefClaveModoNocheAudio = 'modo_noche_audio_activo_v1';

  static final ValueNotifier<bool> modoNocheAudioNotifier =
      ValueNotifier<bool>(false);

  static Future<void> guardarModoNocheAudio(bool activo) async {
    modoNocheAudioNotifier.value = activo;
    final prefs = await _obtenerInstancia();
    await prefs.setBool(_prefClaveModoNocheAudio, activo);
  }

  static Future<bool> obtenerModoNocheAudio() async {
    final prefs = await _obtenerInstancia();
    final activo = prefs.getBool(_prefClaveModoNocheAudio) ?? false;
    if (modoNocheAudioNotifier.value != activo) {
      modoNocheAudioNotifier.value = activo;
    }
    return activo;
  }

  // ===================== CONTROLES EN LÍNEA EN PANEL LATERAL =====================
  static const String _prefClaveControlesEnLineaPanel =
      'controles_en_linea_panel_v1';

  static final ValueNotifier<bool> controlesEnLineaPanelNotifier =
      ValueNotifier<bool>(true);

  static Future<void> guardarControlesEnLineaPanel(bool activo) async {
    controlesEnLineaPanelNotifier.value = activo;
    final prefs = await _obtenerInstancia();
    await prefs.setBool(_prefClaveControlesEnLineaPanel, activo);
  }

  static Future<bool> obtenerControlesEnLineaPanel() async {
    final prefs = await _obtenerInstancia();
    final activo = prefs.getBool(_prefClaveControlesEnLineaPanel) ?? true;
    if (controlesEnLineaPanelNotifier.value != activo) {
      controlesEnLineaPanelNotifier.value = activo;
    }
    return activo;
  }

  // ===================== BADGES DE ESTADO ACTIVO EN HUD =====================
  static const String _prefClaveBadgesEstadoHud = 'badges_estado_hud_v1';

  static final ValueNotifier<bool> badgesEstadoHudNotifier =
      ValueNotifier<bool>(true);

  static Future<void> guardarBadgesEstadoHud(bool activo) async {
    badgesEstadoHudNotifier.value = activo;
    final prefs = await _obtenerInstancia();
    await prefs.setBool(_prefClaveBadgesEstadoHud, activo);
  }

  static Future<bool> obtenerBadgesEstadoHud() async {
    final prefs = await _obtenerInstancia();
    final activo = prefs.getBool(_prefClaveBadgesEstadoHud) ?? true;
    if (badgesEstadoHudNotifier.value != activo) {
      badgesEstadoHudNotifier.value = activo;
    }
    return activo;
  }

  // ===================== HORA Y BATERÍA EN PANTALLA COMPLETA =====================
  static const String _prefClaveHoraYBateriaHud = 'hora_bateria_hud_v1';

  static final ValueNotifier<bool> horaYBateriaHudNotifier =
      ValueNotifier<bool>(true);

  static Future<void> guardarHoraYBateriaHud(bool activo) async {
    horaYBateriaHudNotifier.value = activo;
    final prefs = await _obtenerInstancia();
    await prefs.setBool(_prefClaveHoraYBateriaHud, activo);
  }

  static Future<bool> obtenerHoraYBateriaHud() async {
    final prefs = await _obtenerInstancia();
    final activo = prefs.getBool(_prefClaveHoraYBateriaHud) ?? true;
    if (horaYBateriaHudNotifier.value != activo) {
      horaYBateriaHudNotifier.value = activo;
    }
    return activo;
  }

  // ===================== BÚSQUEDA FINA EN SCRUBBER =====================
  static const String _prefClaveBusquedaFinaScrubber =
      'busqueda_fina_scrubber_v1';

  static final ValueNotifier<bool> busquedaFinaScrubberNotifier =
      ValueNotifier<bool>(true);

  static Future<void> guardarBusquedaFinaScrubber(bool activo) async {
    busquedaFinaScrubberNotifier.value = activo;
    final prefs = await _obtenerInstancia();
    await prefs.setBool(_prefClaveBusquedaFinaScrubber, activo);
  }

  static Future<bool> obtenerBusquedaFinaScrubber() async {
    final prefs = await _obtenerInstancia();
    final activo = prefs.getBool(_prefClaveBusquedaFinaScrubber) ?? true;
    if (busquedaFinaScrubberNotifier.value != activo) {
      busquedaFinaScrubberNotifier.value = activo;
    }
    return activo;
  }

  // ===================== TIEMPO RESTANTE VS DURACIÓN TOTAL =====================
  static const String _prefClaveMostrarTiempoRestante =
      'mostrar_tiempo_restante_hud_v1';

  static final ValueNotifier<bool> mostrarTiempoRestanteNotifier =
      ValueNotifier<bool>(true);

  static Future<void> guardarMostrarTiempoRestante(bool restante) async {
    mostrarTiempoRestanteNotifier.value = restante;
    final prefs = await _obtenerInstancia();
    await prefs.setBool(_prefClaveMostrarTiempoRestante, restante);
  }

  static Future<bool> obtenerMostrarTiempoRestante() async {
    final prefs = await _obtenerInstancia();
    final restante = prefs.getBool(_prefClaveMostrarTiempoRestante) ?? true;
    if (mostrarTiempoRestanteNotifier.value != restante) {
      mostrarTiempoRestanteNotifier.value = restante;
    }
    return restante;
  }

  // ===================== CAPÍTULO ACTUAL SOBRE LA BARRA =====================
  static const String _prefClaveMostrarCapituloEnBarra =
      'mostrar_capitulo_en_barra_v1';

  static final ValueNotifier<bool> mostrarCapituloEnBarraNotifier =
      ValueNotifier<bool>(true);

  static Future<void> guardarMostrarCapituloEnBarra(bool activo) async {
    mostrarCapituloEnBarraNotifier.value = activo;
    final prefs = await _obtenerInstancia();
    await prefs.setBool(_prefClaveMostrarCapituloEnBarra, activo);
  }

  static Future<bool> obtenerMostrarCapituloEnBarra() async {
    final prefs = await _obtenerInstancia();
    final activo = prefs.getBool(_prefClaveMostrarCapituloEnBarra) ?? true;
    if (mostrarCapituloEnBarraNotifier.value != activo) {
      mostrarCapituloEnBarraNotifier.value = activo;
    }
    return activo;
  }

  // ===================== BARRA LATERAL ALFABÉTICA (ÍNDICE A-Z) =====================
  static const String _prefClaveBarraIndiceAlfabetico =
      'barra_indice_alfabetico_v1';

  static final ValueNotifier<bool> barraIndiceAlfabeticoNotifier =
      ValueNotifier<bool>(true);

  static Future<void> guardarBarraIndiceAlfabetico(bool activo) async {
    barraIndiceAlfabeticoNotifier.value = activo;
    final prefs = await _obtenerInstancia();
    await prefs.setBool(_prefClaveBarraIndiceAlfabetico, activo);
  }

  static Future<bool> obtenerBarraIndiceAlfabetico() async {
    final prefs = await _obtenerInstancia();
    final activo = prefs.getBool(_prefClaveBarraIndiceAlfabetico) ?? true;
    if (barraIndiceAlfabeticoNotifier.value != activo) {
      barraIndiceAlfabeticoNotifier.value = activo;
    }
    return activo;
  }

  // ===================== ESTILO DE CONTROLES DEL REPRODUCTOR =====================
  static const String _prefClaveEstiloControlesReproductor =
      'estilo_controles_reproductor_v1';

  /// Notificador reactivo del estilo de controles del reproductor
  /// (`estandar` por defecto para que el modo minimalista sea 100% opcional).
  static final ValueNotifier<EstiloControlesReproductor>
  estiloControlesReproductorNotifier =
      ValueNotifier<EstiloControlesReproductor>(
        EstiloControlesReproductor.estandar,
      );

  /// Guarda el estilo de controles del reproductor y notifica en vivo al HUD.
  static Future<void> guardarEstiloControlesReproductor(
    EstiloControlesReproductor estilo,
  ) async {
    estiloControlesReproductorNotifier.value = estilo;
    final prefs = await _obtenerInstancia();
    await prefs.setString(_prefClaveEstiloControlesReproductor, estilo.clave);
  }

  /// Recupera el estilo de controles del reproductor (por defecto `estandar`).
  static Future<EstiloControlesReproductor>
  obtenerEstiloControlesReproductor() async {
    final prefs = await _obtenerInstancia();
    final estilo = EstiloControlesReproductor.desdeClave(
      prefs.getString(_prefClaveEstiloControlesReproductor),
    );
    if (estiloControlesReproductorNotifier.value != estilo) {
      estiloControlesReproductorNotifier.value = estilo;
    }
    return estilo;
  }

  // ===================== COLOR DE ACENTO DE LA APLICACIÓN =====================
  static const String _prefClavePaletaAcento = 'paleta_acento_app_v1';

  /// Notificador reactivo de la paleta de color de acento activa en toda la app.
  static final ValueNotifier<PaletaAcentoApp> paletaAcentoNotifier =
      ValueNotifier<PaletaAcentoApp>(PaletaAcentoApp.porDefecto);

  /// Guarda la paleta de acento elegida y actualiza de inmediato toda la interfaz.
  static Future<void> guardarPaletaAcento(PaletaAcentoApp paleta) async {
    ColoresApp.establecerPaleta(paleta);
    paletaAcentoNotifier.value = paleta;
    final prefs = await _obtenerInstancia();
    await prefs.setString(_prefClavePaletaAcento, paleta.clave);
  }

  /// Recupera la paleta de acento guardada (por defecto [PaletaAcentoApp.porDefecto]).
  static Future<PaletaAcentoApp> obtenerPaletaAcento() async {
    final prefs = await _obtenerInstancia();
    final paleta = PaletaAcentoApp.desdeClave(
      prefs.getString(_prefClavePaletaAcento),
    );
    ColoresApp.establecerPaleta(paleta);
    if (paletaAcentoNotifier.value != paleta) {
      paletaAcentoNotifier.value = paleta;
    }
    return paleta;
  }

  // ===================== AVISO "A CONTINUACIÓN" (PREVIEW SIGUIENTE VIDEO) =====================
  static const String _prefClaveConfigAvisoSiguiente =
      'config_aviso_siguiente_video_v1';

  /// Notificador reactivo de la configuración del mini aviso "A continuación"
  /// (tiempo antes del final, posición, cantidad de frames aleatorios e intervalo).
  static final ValueNotifier<ConfigAvisoSiguienteVideo>
  configAvisoSiguienteNotifier = ValueNotifier<ConfigAvisoSiguienteVideo>(
    ConfigAvisoSiguienteVideo.porDefecto,
  );

  /// Guarda la configuración del aviso "A continuación" y actualiza la UI en vivo.
  static Future<void> guardarConfigAvisoSiguiente(
    ConfigAvisoSiguienteVideo config,
  ) async {
    final norm = config.normalizar();
    configAvisoSiguienteNotifier.value = norm;
    final prefs = await _obtenerInstancia();
    await prefs.setString(_prefClaveConfigAvisoSiguiente, norm.aJson());
  }

  /// Recupera desde disco la configuración del aviso "A continuación".
  static Future<ConfigAvisoSiguienteVideo> obtenerConfigAvisoSiguiente() async {
    final prefs = await _obtenerInstancia();
    final config = ConfigAvisoSiguienteVideo.desdeJson(
      prefs.getString(_prefClaveConfigAvisoSiguiente),
    );
    if (configAvisoSiguienteNotifier.value != config) {
      configAvisoSiguienteNotifier.value = config;
    }
    return config;
  }

  // ===================== FONDO DIFUMINADO (MODO AMBIENTE) =====================
  static const String _prefClaveConfigFondoDifuminado =
      'config_fondo_difuminado_v1';

  /// Notificador reactivo de la configuración del fondo difuminado en el reproductor.
  static final ValueNotifier<ConfigFondoDifuminado>
  configFondoDifuminadoNotifier = ValueNotifier<ConfigFondoDifuminado>(
    ConfigFondoDifuminado.porDefecto,
  );

  /// Guarda la configuración del fondo difuminado y actualiza el reproductor en vivo.
  static Future<void> guardarConfigFondoDifuminado(
    ConfigFondoDifuminado config,
  ) async {
    final norm = config.normalizar();
    configFondoDifuminadoNotifier.value = norm;
    final prefs = await _obtenerInstancia();
    await prefs.setString(_prefClaveConfigFondoDifuminado, norm.aJson());
  }

  /// Recupera desde disco la configuración del fondo difuminado.
  static Future<ConfigFondoDifuminado> obtenerConfigFondoDifuminado() async {
    final prefs = await _obtenerInstancia();
    final config = ConfigFondoDifuminado.desdeJson(
      prefs.getString(_prefClaveConfigFondoDifuminado),
    );
    if (configFondoDifuminadoNotifier.value != config) {
      configFondoDifuminadoNotifier.value = config;
    }
    return config;
  }

  // ===================== GLASSMORPHISM UI (VIDRIO ESMERILADO) =====================
  static const String _prefClaveConfigGlassmorphism = 'config_glassmorphism_v1';

  /// Notificador reactivo del efecto Glassmorphism ajustable en superficies
  /// flotantes clave y botones puntuales del reproductor.
  static final ValueNotifier<ConfigGlassmorphism> configGlassmorphismNotifier =
      ValueNotifier<ConfigGlassmorphism>(ConfigGlassmorphism.porDefecto);

  /// Guarda la configuración de Glassmorphism y actualiza la interfaz en vivo.
  static Future<void> guardarConfigGlassmorphism(
    ConfigGlassmorphism config,
  ) async {
    final norm = config.normalizar();
    configGlassmorphismNotifier.value = norm;
    final prefs = await _obtenerInstancia();
    await prefs.setString(_prefClaveConfigGlassmorphism, norm.aJson());
  }

  /// Recupera desde disco la configuración de Glassmorphism.
  static Future<ConfigGlassmorphism> obtenerConfigGlassmorphism() async {
    final prefs = await _obtenerInstancia();
    final config = ConfigGlassmorphism.desdeJson(
      prefs.getString(_prefClaveConfigGlassmorphism),
    );
    if (configGlassmorphismNotifier.value != config) {
      configGlassmorphismNotifier.value = config;
    }
    return config;
  }

  // ===================== BOTÓN FLOTANTE DE DESBLOQUEO =====================
  static const String _prefClaveConfigBotonDesbloqueo =
      'config_boton_desbloqueo_v1';

  /// Notificador reactivo del tamaño, posición y estilo del botón de desbloqueo
  /// del reproductor cuando la pantalla está bloqueada.
  static final ValueNotifier<ConfigBotonDesbloqueo>
  configBotonDesbloqueoNotifier = ValueNotifier<ConfigBotonDesbloqueo>(
    ConfigBotonDesbloqueo.porDefecto,
  );

  /// Guarda la configuración del botón de desbloqueo y actualiza la UI en vivo.
  static Future<void> guardarConfigBotonDesbloqueo(
    ConfigBotonDesbloqueo config,
  ) async {
    final norm = config.normalizar();
    configBotonDesbloqueoNotifier.value = norm;
    final prefs = await _obtenerInstancia();
    await prefs.setString(_prefClaveConfigBotonDesbloqueo, norm.aJson());
  }

  /// Recupera desde disco la configuración del botón de desbloqueo.
  static Future<ConfigBotonDesbloqueo> obtenerConfigBotonDesbloqueo() async {
    final prefs = await _obtenerInstancia();
    final config = ConfigBotonDesbloqueo.desdeJson(
      prefs.getString(_prefClaveConfigBotonDesbloqueo),
    );
    if (configBotonDesbloqueoNotifier.value != config) {
      configBotonDesbloqueoNotifier.value = config;
    }
    return config;
  }

  // ===================== TAMAÑO DEL MINI-REPRODUCTOR FLOTANTE =====================
  static const String _prefClaveTamanoMiniReproductor =
      'tamano_mini_reproductor_v1';

  /// Notificador reactivo del tamaño elegido para el mini-reproductor flotante.
  static final ValueNotifier<TamanoMiniReproductor>
  tamanoMiniReproductorNotifier = ValueNotifier<TamanoMiniReproductor>(
    TamanoMiniReproductor.porDefecto,
  );

  /// Guarda el tamaño del mini-reproductor flotante y actualiza la tarjeta en vivo.
  static Future<void> guardarTamanoMiniReproductor(
    TamanoMiniReproductor tamano,
  ) async {
    tamanoMiniReproductorNotifier.value = tamano;
    final prefs = await _obtenerInstancia();
    await prefs.setString(_prefClaveTamanoMiniReproductor, tamano.clave);
  }

  /// Recupera desde disco el tamaño configurado del mini-reproductor flotante.
  static Future<TamanoMiniReproductor> obtenerTamanoMiniReproductor() async {
    final prefs = await _obtenerInstancia();
    final tamano = TamanoMiniReproductor.desdeClave(
      prefs.getString(_prefClaveTamanoMiniReproductor),
    );
    if (tamanoMiniReproductorNotifier.value != tamano) {
      tamanoMiniReproductorNotifier.value = tamano;
    }
    return tamano;
  }

  // ===================== CACHÉ DE PISTAS (AUDIO Y SUBTÍTULOS) POR VIDEO =====================
  static const String _prefClaveCachePistasVideos =
      'cache_pistas_audio_subtitulos_v1';

  /// Límite LRU de videos recordados en la caché de pistas para mantener
  /// lecturas/escrituras sub-milisegundo sin inflar SharedPreferences.
  static const int maxEntradasCachePistasVideos = 500;

  static Future<T> _encolarEscrituraPistas<T>(
    Future<T> Function() operacion,
  ) {
    final previa = _ultimaEscrituraPistas;
    final siguiente = previa == null
        ? operacion()
        : previa.catchError((_) {}).then((_) => operacion());
    late final Future<void> marcador;
    marcador = siguiente.then((_) {}, onError: (_) {}).whenComplete(() {
      if (identical(_ultimaEscrituraPistas, marcador)) {
        _ultimaEscrituraPistas = null;
      }
    });
    _ultimaEscrituraPistas = marcador;
    return siguiente;
  }

  static Map<String, ConfiguracionPistasVideo> _cargarCachePistasDesdePrefs(
    SharedPreferences prefs,
  ) {
    final existente = _cachePistasVideos;
    if (existente != null) return existente;

    final resultado = <String, ConfiguracionPistasVideo>{};
    final jsonStr = prefs.getString(_prefClaveCachePistasVideos);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final dec = jsonDecode(jsonStr);
        if (dec is Map) {
          for (final entrada in dec.entries) {
            final clave = entrada.key.toString();
            final valor = entrada.value;
            if (clave.isEmpty || valor is! Map) continue;
            final config = ConfiguracionPistasVideo.desdeMapa(
              valor.map((k, v) => MapEntry(k.toString(), v)),
            );
            if (config != null) {
              resultado[clave] = config;
            }
          }
        }
      } catch (_) {}
    }

    _cachePistasVideos = resultado;
    return resultado;
  }

  static Future<void> _persistirCachePistasEnPrefs(
    SharedPreferences prefs,
    Map<String, ConfiguracionPistasVideo> mapa,
  ) async {
    if (mapa.length > maxEntradasCachePistasVideos) {
      final ordenadas = mapa.entries.toList(growable: false)
        ..sort(
          (a, b) => b.value.actualizadoEnMs.compareTo(a.value.actualizadoEnMs),
        );
      mapa
        ..clear()
        ..addEntries(ordenadas.take(maxEntradasCachePistasVideos));
    }

    final serializable = <String, Map<String, dynamic>>{};
    for (final entrada in mapa.entries) {
      if (entrada.value.tienePersonalizacion) {
        serializable[entrada.key] = entrada.value.aMapa();
      }
    }

    if (serializable.isEmpty) {
      await prefs.remove(_prefClaveCachePistasVideos);
    } else {
      await prefs.setString(
        _prefClaveCachePistasVideos,
        jsonEncode(serializable),
      );
    }
  }

  /// Obtiene la configuración de pistas de audio y subtítulos guardada en caché
  /// para [rutaVideo] (`null` si el video nunca se personalizó).
  static Future<ConfiguracionPistasVideo?> obtenerConfiguracionPistasVideo(
    String rutaVideo,
  ) async {
    if (rutaVideo.trim().isEmpty) return null;
    final cacheRam = _cachePistasVideos;
    if (cacheRam != null) {
      return cacheRam[rutaVideo];
    }
    final prefs = await _obtenerInstancia();
    final cache = _cargarCachePistasDesdePrefs(prefs);
    return cache[rutaVideo];
  }

  /// Guarda en caché RAM + disco la configuración de audio y subtítulos de [rutaVideo].
  static Future<void> guardarConfiguracionPistasVideo(
    String rutaVideo,
    ConfiguracionPistasVideo config,
  ) {
    if (rutaVideo.trim().isEmpty) return Future<void>.value();
    if (!config.tienePersonalizacion) {
      return eliminarConfiguracionPistasVideo(rutaVideo);
    }

    final cacheRam = _cachePistasVideos;
    if (cacheRam != null) {
      cacheRam[rutaVideo] = config;
    }

    return _encolarEscrituraPistas(() async {
      final prefs = await _obtenerInstancia();
      final cache = _cargarCachePistasDesdePrefs(prefs);
      cache[rutaVideo] = config;
      await _persistirCachePistasEnPrefs(prefs, cache);
    });
  }

  /// Elimina de la caché la configuración de pistas guardada para [rutaVideo].
  static Future<void> eliminarConfiguracionPistasVideo(String rutaVideo) {
    if (rutaVideo.trim().isEmpty) return Future<void>.value();
    final eliminadoEnRam = _cachePistasVideos?.remove(rutaVideo) != null;

    return _encolarEscrituraPistas(() async {
      final prefs = await _obtenerInstancia();
      final cache = _cargarCachePistasDesdePrefs(prefs);
      final eliminadoEnDisco = cache.remove(rutaVideo) != null;
      if (eliminadoEnRam || eliminadoEnDisco) {
        await _persistirCachePistasEnPrefs(prefs, cache);
      }
    });
  }

  /// Hidrata en paralelo todas las preferencias reactivas de UI y reproducción.
  static Future<void> cargarPreferenciasAvanzadas() async {
    await Future.wait([
      obtenerPaletaAcento(),
      obtenerOpacidadPaneles(),
      obtenerCarruselMasVideos(),
      obtenerEstilizadoSubtitulos(),
      obtenerEstiloSubtitulos(),
      obtenerModoNocheAudio(),
      obtenerControlesEnLineaPanel(),
      obtenerBadgesEstadoHud(),
      obtenerHoraYBateriaHud(),
      obtenerBusquedaFinaScrubber(),
      obtenerMostrarTiempoRestante(),
      obtenerMostrarCapituloEnBarra(),
      obtenerBarraIndiceAlfabetico(),
      obtenerEstiloControlesReproductor(),
      obtenerConfigAvisoSiguiente(),
      obtenerConfigFondoDifuminado(),
      obtenerConfigGlassmorphism(),
      obtenerConfigBotonDesbloqueo(),
      obtenerTamanoMiniReproductor(),
    ]);
  }
}
