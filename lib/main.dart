import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:media_kit/media_kit.dart';
import 'constantes/colores_app.dart';
import 'constantes/temas_app.dart';
import 'pantallas/pantalla_principal.dart';
import 'servicios/piscina_reproductor.dart';
import 'servicios/servicio_miniaturas_video.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  // Desbloqueo de la tasa de refresco máxima del hardware (144Hz / 120Hz)
  // en paneles compatibles para fluidez absoluta a 6.9ms por fotograma.
  if (Platform.isAndroid) {
    try {
      await FlutterDisplayMode.setHighRefreshRate();
    } catch (_) {
      // Silencioso en emuladores o dispositivos sin soporte
    }
  }

  // Optimización de memoria RAM: 300 miniaturas acotadas (~22-35 MB) en caché GPU/RAM
  // evita re-decodificar JPEGs al desplazarse arriba y abajo por bibliotecas grandes.
  PaintingBinding.instance.imageCache.maximumSizeBytes =
      64 * 1024 * 1024; // 64 MB
  PaintingBinding.instance.imageCache.maximumSize = 300;

  // Inicializar e indexar en RAM el directorio de miniaturas de forma asíncrona
  unawaited(ServicioMiniaturasVideo.inicializar());

  // Configuración de estilo de la barra de estado y navegación
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: ColoresApp.fondoSecundario,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  runApp(const AplicacionReproductorMP4());

  // Precalentar una instancia de libmpv tras el primer frame para apertura <50ms
  WidgetsBinding.instance.addPostFrameCallback((_) {
    PiscinaReproductor.instancia.precalentarEnSegundoPlano();
  });
}

/// Widget raíz de la aplicación de reproducción de video.
class AplicacionReproductorMP4 extends StatelessWidget {
  const AplicacionReproductorMP4({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Reproductor MP4',
      debugShowCheckedModeBanner: false,
      theme: TemasApp.temaOscuroCine,
      // Físicas de scroll elásticas con alta inercia para navegación fluida a 144Hz
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
      ),
      home: const PantallaPrincipal(),
    );
  }
}

