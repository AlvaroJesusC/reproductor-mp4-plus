import 'package:flutter/material.dart';

/// Paleta de colores oscuros cinemáticos (Nocturne Indigo OLED) para el Reproductor MP4.
///
/// Combina fondos negro carbono OLED con acentos índigo eléctrico y cian polar
/// para ofrecer máxima legibilidad, contraste limpio y protagonismo a las miniaturas.
class ColoresApp {
  // Fondos principales (Modo Oscuro Carbono OLED)
  static const Color fondoPrincipal = Color(0xFF090B10);
  static const Color fondoSecundario = Color(0xFF10131C);
  static const Color fondoTarjeta = Color(0xFF161B26);
  static const Color fondoTarjetaElevada = Color(0xFF1E2433);
  static const Color fondoReproductor = Color(0xFF000000);

  // Acentos y marcas (Índigo Eléctrico + Cian Polar + Esmeralda)
  static const Color acentoPrimario = Color(
    0xFF6366F1,
  ); // Índigo eléctrico moderno (alto contraste con blanco y OLED)
  static const Color acentoPrimarioOscuro = Color(
    0xFF4F46E5,
  ); // Índigo profundo para gradientes limpios
  static const Color acentoSecundario = Color(
    0xFF818CF8,
  ); // Índigo luminoso para textos destacados y gradientes
  static const Color acentoAmbar = Color(
    0xFF38BDF8,
  ); // Cian polar para tiempo restante e indicadores de progreso
  static const Color acentoAzul = Color(
    0xFF38BDF8,
  ); // Cian para brillo y colecciones de carpetas
  static const Color acentoVerde = Color(
    0xFF10B981,
  ); // Verde esmeralda moderno para completados
  static const Color acentoBoost = Color(
    0xFFF59E0B,
  ); // Ámbar cálido luminoso para amplificador de audio (>100%)
  static const Color acentoFavorito = Color(
    0xFFFBBF24,
  ); // Dorado cálido refinado para estrellas de favoritos

  // Textos
  static const Color textoPrincipal = Color(0xFFF8FAFC); // Blanco slate nítido
  static const Color textoSecundario = Color(
    0xFF94A3B8,
  ); // Gris pizarra refinado
  static const Color textoAtenuado = Color(
    0xFF64748B,
  ); // Atenuado para badges y metadatos secundarios

  // Estados de reproducción
  static const Color barraProgreso = Color(0xFF6366F1);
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
    0x55818CF8,
  ); // Borde índigo suave para estados activos y enfoque
  static const Color fondoPastillaTiempo = Color(
    0xCC090B10,
  ); // Pastilla oscura semitransparente sobre miniatura
  static const Color fondoModalTranslucido = Color(
    0x66090B10,
  ); // Fondo al 40% de opacidad para modales y opciones sobre video
}
