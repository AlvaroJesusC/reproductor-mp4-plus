/// Lógica pura para el Modo Noche de audio en `libmpv` sin cortes ni chasquidos.
///
/// En lugar de insertar o quitar `af` durante la reproducción (lo que obliga a
/// `libmpv` a destruir el grafo de filtros y vaciar el buffer de salida de audio,
/// provocando un corte audible), el ecualizador de 3 bandas se monta una sola vez
/// en estado neutro (`g=0`) con etiquetas estables y su ganancia se modula en vivo
/// con `af-command` mediante una rampa suave (*ease-in-out*).
class GananciasModoNoche {
  /// Atenuación de graves/explosiones en 80 Hz (`0.0` a `-7.0` dB).
  final String bajosDb;

  /// Realce de banda de diálogos en 2 kHz (`0.0` a `+5.0` dB).
  final String vocesDb;

  /// Suavizado de agudos estridentes en 10 kHz (`0.0` a `-3.0` dB).
  final String agudosDb;

  const GananciasModoNoche({
    required this.bajosDb,
    required this.vocesDb,
    required this.agudosDb,
  });
}

class LogicaModoNocheAudio {
  LogicaModoNocheAudio._();

  static const String etiquetaBajos = 'noche_bajos';
  static const String etiquetaVoces = 'noche_voces';
  static const String etiquetaAgudos = 'noche_agudos';

  static const double gananciaBajosObjetivoDb = -7.0;
  static const double gananciaVocesObjetivoDb = 5.0;
  static const double gananciaAgudosObjetivoDb = -3.0;

  /// Cantidad de pasos de la rampa suave al activar o desactivar (~180 ms totales).
  static const int pasosRampa = 6;

  /// Intervalo entre cada actualización de ganancia durante la rampa.
  static const Duration intervaloPasoRampa = Duration(milliseconds: 30);

  /// Curva cúbica *smoothstep* (`3u² - 2u³`) para entrada y salida sin saltos bruscos.
  static double curvaSuave(double u) {
    final x = u.clamp(0.0, 1.0);
    return x * x * (3.0 - 2.0 * x);
  }

  /// Calcula las ganancias en decibelios para una [intensidad] normalizada en `[0.0, 1.0]`.
  static GananciasModoNoche calcularGanancias(double intensidad) {
    final t = intensidad.clamp(0.0, 1.0);
    return GananciasModoNoche(
      bajosDb: _formatearDb(gananciaBajosObjetivoDb * t),
      vocesDb: _formatearDb(gananciaVocesObjetivoDb * t),
      agudosDb: _formatearDb(gananciaAgudosObjetivoDb * t),
    );
  }

  /// Construye la cadena `af` persistente con 3 filtros `equalizer` etiquetados
  /// compatibles con `ff_af_equalizer` de `media_kit_libs_android_video`.
  static String construirCadenaAf({double intensidad = 0.0}) {
    final g = calcularGanancias(intensidad);
    return '@$etiquetaBajos:lavfi=[equalizer=f=80:width_type=o:w=1.5:g=${g.bajosDb}],'
        '@$etiquetaVoces:lavfi=[equalizer=f=2000:width_type=o:w=1.8:g=${g.vocesDb}],'
        '@$etiquetaAgudos:lavfi=[equalizer=f=10000:width_type=o:w=1.5:g=${g.agudosDb}]';
  }

  /// Construye los 3 comandos `af-command` para actualizar ganancias en caliente
  /// sin reiniciar ni vaciar el buffer de audio de `libmpv`.
  static List<List<String>> construirComandosGanancia(double intensidad) {
    final g = calcularGanancias(intensidad);
    return <List<String>>[
      <String>['af-command', etiquetaBajos, 'g', g.bajosDb],
      <String>['af-command', etiquetaVoces, 'g', g.vocesDb],
      <String>['af-command', etiquetaAgudos, 'g', g.agudosDb],
    ];
  }

  /// Genera la secuencia de intensidades suavizadas desde [inicio] hasta [fin].
  static List<double> generarPasosRampa({
    required double inicio,
    required double fin,
    int pasos = pasosRampa,
  }) {
    final a = inicio.clamp(0.0, 1.0);
    final b = fin.clamp(0.0, 1.0);
    if ((a - b).abs() < 0.001 || pasos <= 1) {
      return <double>[b];
    }
    final lista = <double>[];
    for (var i = 1; i <= pasos; i++) {
      final progreso = curvaSuave(i / pasos);
      lista.add(a + (b - a) * progreso);
    }
    return lista;
  }

  static String _formatearDb(double valor) {
    if (valor.abs() < 0.005) return '0';
    return valor.toStringAsFixed(2);
  }
}
