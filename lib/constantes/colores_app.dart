import 'package:flutter/material.dart';
import '../modelos/modelo_paleta_acento.dart';

/// Paleta de colores oscuros cinemáticos con color de acento personalizable.
///
/// Mantiene el fondo oscuro azulino profundo OLED y expone tokens de acento
/// dinámicos alimentados por [PaletaAcentoApp] para que toda la app cambie de
/// tono en tiempo real desde Ajustes.
class ColoresApp {
  static PaletaAcentoApp _paletaActiva = PaletaAcentoApp.porDefecto;

  /// Paleta de acento actualmente activa.
  static PaletaAcentoApp get paletaActiva => _paletaActiva;

  /// Actualiza la paleta de acento activa en memoria.
  static void establecerPaleta(PaletaAcentoApp paleta) {
    _paletaActiva = paleta;
  }

  // Fondos principales (Modo Oscuro Azulino OLED — intactos)
  static const Color fondoPrincipal = Color(0xFF090B10);
  static const Color fondoSecundario = Color(0xFF10131C);
  static const Color fondoTarjeta = Color(0xFF161B26);
  static const Color fondoTarjetaElevada = Color(0xFF1E2433);
  static const Color fondoReproductor = Color(0xFF000000);

  // Acentos dinámicos según la paleta elegida en Ajustes
  static Color get acentoPrimario => _paletaActiva.acentoPrimario;
  static Color get acentoPrimarioOscuro => _paletaActiva.acentoPrimarioOscuro;
  static Color get acentoSecundario => _paletaActiva.acentoSecundario;
  static Color get textoSobreAcento => _paletaActiva.textoSobreAcento;
  static Color get acentoAmbar => _paletaActiva.acentoAmbar;
  static Color get acentoAzul => _paletaActiva.acentoAzul;
  static const Color acentoVerde = Color(
    0xFF10B981,
  ); // Verde esmeralda moderno para completados
  static const Color acentoBoost = Color(
    0xFFFF6B35,
  ); // Coral naranja luminoso para amplificador de audio (>100%)
  static const Color acentoFavorito = Color(
    0xFFFCD34D,
  ); // Oro claro para estrellas de favoritos
  static const Color acentoError = Color(
    0xFFEF4444,
  ); // Rojo legible para avisos de error en modo oscuro

  // Textos
  static const Color textoPrincipal = Color(0xFFF8FAFC); // Blanco slate nítido
  static const Color textoSecundario = Color(
    0xFF94A3B8,
  ); // Gris pizarra refinado
  static const Color textoAtenuado = Color(
    0xFF64748B,
  ); // Atenuado para badges y metadatos secundarios

  // Estados de reproducción
  static Color get barraProgreso => _paletaActiva.acentoPrimario;
  static const Color barraBuffer = Color(0x66FFFFFF);
  static const Color barraFondo = Color(0x2EFFFFFF);

  // Superposiciones de controles (Glassmorphism ligero & OSD)
  static const Color superposicionControles = Color(0x99000000);
  static const Color fondoOSD = Color(0xCC10131C);
  static const Color bordeOSD = Color(0x38FFFFFF);

  // Acabado cinemático premium
  static const Color bordeSutil = Color(
    0x14FFFFFF,
  ); // Micro-borde translúcido (8% blanco)
  static const Color bordeElevado = Color(
    0x26FFFFFF,
  ); // Micro-borde para tarjetas destacadas
  static Color get bordeAcento => _paletaActiva.bordeAcento;
  static const Color fondoPastillaTiempo = Color(
    0xCC090B10,
  ); // Pastilla oscura semitransparente sobre miniatura
  static const Color fondoModalTranslucido = Color(
    0x66090B10,
  ); // Fondo al 40% de opacidad para modales y opciones sobre video
}
