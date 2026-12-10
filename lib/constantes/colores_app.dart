import 'package:flutter/material.dart';

/// Paleta de colores oscuros cinemáticos (Obsidian Cinema Gold) para el Reproductor MP4.
///
/// Mantiene el fondo oscuro azulino profundo OLED y usa acentos cálidos en ámbar
/// dorado complementarios para máximo contraste visual y legibilidad sin saturar.
class ColoresApp {
  // Fondos principales (Modo Oscuro Azulino OLED — intactos)
  static const Color fondoPrincipal = Color(0xFF090B10);
  static const Color fondoSecundario = Color(0xFF10131C);
  static const Color fondoTarjeta = Color(0xFF161B26);
  static const Color fondoTarjetaElevada = Color(0xFF1E2433);
  static const Color fondoReproductor = Color(0xFF000000);

  // Acentos cálidos complementarios (Ámbar Dorado + Cobre + Esmeralda)
  static const Color acentoPrimario = Color(
    0xFFF59E0B,
  ); // Ámbar dorado cinematográfico (contraste ~8.9:1 sobre fondo oscuro azulino)
  static const Color acentoPrimarioOscuro = Color(
    0xFFD97706,
  ); // Ámbar cobre profundo para gradientes limpios
  static const Color acentoSecundario = Color(
    0xFFFBBF24,
  ); // Oro luminoso para textos destacados e iconos activos
  static const Color textoSobreAcento = Color(
    0xFF090B10,
  ); // Texto/icono oscuro nítido sobre botones dorados
  static const Color acentoAmbar = Color(
    0xFFFBBF24,
  ); // Dorado cálido para tiempo restante e indicadores de progreso
  static const Color acentoAzul = Color(
    0xFFF59E0B,
  ); // Acento coordinado para colecciones de carpetas e indicadores
  static const Color acentoVerde = Color(
    0xFF10B981,
  ); // Verde esmeralda moderno para completados
  static const Color acentoBoost = Color(
    0xFFFF6B35,
  ); // Coral naranja luminoso para amplificador de audio (>100%)
  static const Color acentoFavorito = Color(
    0xFFFCD34D,
  ); // Oro claro para estrellas de favoritos

  // Textos
  static const Color textoPrincipal = Color(0xFFF8FAFC); // Blanco slate nítido
  static const Color textoSecundario = Color(
    0xFF94A3B8,
  ); // Gris pizarra refinado
  static const Color textoAtenuado = Color(
    0xFF64748B,
  ); // Atenuado para badges y metadatos secundarios

  // Estados de reproducción
  static const Color barraProgreso = Color(0xFFF59E0B);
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
  static const Color bordeAcento = Color(
    0x5CF59E0B,
  ); // Borde dorado suave para estados activos y enfoque
  static const Color fondoPastillaTiempo = Color(
    0xCC090B10,
  ); // Pastilla oscura semitransparente sobre miniatura
  static const Color fondoModalTranslucido = Color(
    0x66090B10,
  ); // Fondo al 40% de opacidad para modales y opciones sobre video
}
