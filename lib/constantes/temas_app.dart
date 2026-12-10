import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'colores_app.dart';

/// Configuración de temas visuales cinemáticos (Obsidian Cinema Gold) para el Reproductor MP4.
class TemasApp {
  static ThemeData get temaOscuroCine {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: ColoresApp.fondoPrincipal,
      primaryColor: ColoresApp.acentoPrimario,
      splashColor: ColoresApp.acentoPrimario.withValues(alpha: 0.12),
      highlightColor: Colors.white.withValues(alpha: 0.04),
      colorScheme: const ColorScheme.dark(
        primary: ColoresApp.acentoPrimario,
        secondary: ColoresApp.acentoSecundario,
        tertiary: ColoresApp.acentoVerde,
        surface: ColoresApp.fondoSecundario,
        surfaceContainerHighest: ColoresApp.fondoTarjetaElevada,
        onSurface: ColoresApp.textoPrincipal,
        onPrimary: ColoresApp.textoSobreAcento,
        outline: ColoresApp.bordeSutil,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: ColoresApp.fondoSecundario,
        foregroundColor: ColoresApp.textoPrincipal,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        shape: Border(
          bottom: BorderSide(color: ColoresApp.bordeSutil, width: 0.8),
        ),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarColor: ColoresApp.fondoSecundario,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        titleTextStyle: TextStyle(
          color: ColoresApp.textoPrincipal,
          fontSize: 19,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.15,
        ),
      ),
      cardTheme: CardThemeData(
        color: ColoresApp.fondoTarjeta,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: ColoresApp.bordeSutil, width: 1),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: ColoresApp.fondoSecundario,
        indicatorColor: ColoresApp.acentoPrimario.withValues(alpha: 0.16),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(
              color: ColoresApp.acentoSecundario,
              size: 24,
            );
          }
          return const IconThemeData(
            color: ColoresApp.textoSecundario,
            size: 22,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              color: ColoresApp.acentoSecundario,
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
              letterSpacing: 0.1,
            );
          }
          return const TextStyle(
            color: ColoresApp.textoSecundario,
            fontWeight: FontWeight.w500,
            fontSize: 11.5,
          );
        }),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: ColoresApp.acentoPrimario,
        inactiveTrackColor: ColoresApp.barraFondo,
        thumbColor: ColoresApp.acentoSecundario,
        overlayColor: ColoresApp.acentoPrimario.withValues(alpha: 0.22),
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ColoresApp.fondoSecundario,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: ColoresApp.bordeElevado, width: 1),
        ),
        titleTextStyle: const TextStyle(
          color: ColoresApp.textoPrincipal,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ColoresApp.fondoTarjetaElevada,
        contentTextStyle: const TextStyle(
          color: ColoresApp.textoPrincipal,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: ColoresApp.bordeElevado, width: 1),
        ),
      ),
    );
  }
}
