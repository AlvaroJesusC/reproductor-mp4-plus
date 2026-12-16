import 'package:flutter/material.dart';

/// Paletas de color de acento curadas para el fondo oscuro OLED azulino del reproductor.
///
/// Cada paleta define sus tokens semánticos con alto contraste verificado sobre
/// `#090B10` / `#10131C` y texto legible sobre superficies de acento.
enum PaletaAcentoApp {
  rojoCine(
    clave: 'rojo_cine',
    nombre: 'Rojo Cine',
    descripcion: 'Carmesí intenso estilo sala de cine',
    acentoPrimario: Color(0xFFE50914),
    acentoPrimarioOscuro: Color(0xFFB91C1C),
    acentoSecundario: Color(0xFFFF4D5A),
    textoSobreAcento: Color(0xFFFFFFFF),
    acentoAmbar: Color(0xFFFF6B76),
    acentoAzul: Color(0xFFE50914),
    bordeAcento: Color(0x66E50914),
  ),
  azulElectrico(
    clave: 'azul_electrico',
    nombre: 'Azul Eléctrico',
    descripcion: 'Cian limpio armónico con el fondo oscuro',
    acentoPrimario: Color(0xFF0EA5E9),
    acentoPrimarioOscuro: Color(0xFF0284C7),
    acentoSecundario: Color(0xFF38BDF8),
    textoSobreAcento: Color(0xFF090B10),
    acentoAmbar: Color(0xFF38BDF8),
    acentoAzul: Color(0xFF0EA5E9),
    bordeAcento: Color(0x660EA5E9),
  ),
  violetaNocturno(
    clave: 'violeta_nocturno',
    nombre: 'Violeta Nocturno',
    descripcion: 'Índigo luminoso de contraste premium',
    acentoPrimario: Color(0xFF8B5CF6),
    acentoPrimarioOscuro: Color(0xFF6D28D9),
    acentoSecundario: Color(0xFFA78BFA),
    textoSobreAcento: Color(0xFFFFFFFF),
    acentoAmbar: Color(0xFFA78BFA),
    acentoAzul: Color(0xFF8B5CF6),
    bordeAcento: Color(0x668B5CF6),
  ),
  blancoMonocromo(
    clave: 'blanco_monocromo',
    nombre: 'Blanco Monocromo',
    descripcion: 'Minimalista en plata y blanco puro',
    acentoPrimario: Color(0xFFF8FAFC),
    acentoPrimarioOscuro: Color(0xFFCBD5E1),
    acentoSecundario: Color(0xFFE2E8F0),
    textoSobreAcento: Color(0xFF090B10),
    acentoAmbar: Color(0xFFE2E8F0),
    acentoAzul: Color(0xFFE2E8F0),
    bordeAcento: Color(0x5CE2E8F0),
  ),
  verdeEsmeralda(
    clave: 'verde_esmeralda',
    nombre: 'Verde Esmeralda',
    descripcion: 'Menta vibrante de alta legibilidad',
    acentoPrimario: Color(0xFF10B981),
    acentoPrimarioOscuro: Color(0xFF059669),
    acentoSecundario: Color(0xFF34D399),
    textoSobreAcento: Color(0xFF090B10),
    acentoAmbar: Color(0xFF34D399),
    acentoAzul: Color(0xFF10B981),
    bordeAcento: Color(0x6610B981),
  ),
  doradoCine(
    clave: 'dorado_cine',
    nombre: 'Ámbar Dorado',
    descripcion: 'Tono cálido clásico del reproductor',
    acentoPrimario: Color(0xFFF59E0B),
    acentoPrimarioOscuro: Color(0xFFD97706),
    acentoSecundario: Color(0xFFFBBF24),
    textoSobreAcento: Color(0xFF090B10),
    acentoAmbar: Color(0xFFFBBF24),
    acentoAzul: Color(0xFFF59E0B),
    bordeAcento: Color(0x5CF59E0B),
  );

  /// Paleta predeterminada para nuevas instalaciones.
  static const PaletaAcentoApp porDefecto = PaletaAcentoApp.rojoCine;

  /// Identificador estable para persistencia en `SharedPreferences`.
  final String clave;

  /// Nombre visible en la ventana emergente de Ajustes.
  final String nombre;

  /// Descripción breve mostrada debajo del nombre.
  final String descripcion;

  /// Color principal de botones, barras de progreso e indicadores activos.
  final Color acentoPrimario;

  /// Variante más profunda del acento para gradientes y bordes.
  final Color acentoPrimarioOscuro;

  /// Variante luminosa de alto contraste para textos e iconos sobre fondo oscuro.
  final Color acentoSecundario;

  /// Color de texto/icono sobre botones rellenos con [acentoPrimario].
  final Color textoSobreAcento;

  /// Acento para tiempo restante e indicadores de progreso.
  final Color acentoAmbar;

  /// Acento coordinado para colecciones de carpetas e indicadores.
  final Color acentoAzul;

  /// Borde suave translúcido para estados seleccionados y enfoque.
  final Color bordeAcento;

  const PaletaAcentoApp({
    required this.clave,
    required this.nombre,
    required this.descripcion,
    required this.acentoPrimario,
    required this.acentoPrimarioOscuro,
    required this.acentoSecundario,
    required this.textoSobreAcento,
    required this.acentoAmbar,
    required this.acentoAzul,
    required this.bordeAcento,
  });

  /// Resuelve una paleta desde su [clave] persistida o retorna [porDefecto].
  static PaletaAcentoApp desdeClave(String? clave) {
    if (clave == null || clave.isEmpty) return porDefecto;
    for (final paleta in values) {
      if (paleta.clave == clave) return paleta;
    }
    return porDefecto;
  }
}
