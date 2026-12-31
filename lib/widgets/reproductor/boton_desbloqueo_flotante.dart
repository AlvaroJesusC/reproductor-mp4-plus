import 'package:flutter/material.dart';

import '../../modelos/modelo_config_boton_desbloqueo.dart';
import '../../modelos/modelo_config_glassmorphism.dart';
import '../../modelos/modelo_paleta_acento.dart';
import '../../servicios/servicio_preferencias.dart';
import '../superficie_glass.dart';

/// Mapea una [PosicionBotonDesbloqueo] a su [Alignment] correspondiente
/// dentro del lienzo del reproductor o de la vista previa en Ajustes.
Alignment alineacionParaPosicionBotonDesbloqueo(
  PosicionBotonDesbloqueo posicion,
) {
  return switch (posicion) {
    PosicionBotonDesbloqueo.arribaIzquierda => Alignment.topLeft,
    PosicionBotonDesbloqueo.arribaCentro => Alignment.topCenter,
    PosicionBotonDesbloqueo.arribaDerecha => Alignment.topRight,
    PosicionBotonDesbloqueo.centroIzquierda => Alignment.centerLeft,
    PosicionBotonDesbloqueo.centroDerecha => Alignment.centerRight,
    PosicionBotonDesbloqueo.abajoIzquierda => Alignment.bottomLeft,
    PosicionBotonDesbloqueo.abajoCentro => Alignment.bottomCenter,
    PosicionBotonDesbloqueo.abajoDerecha => Alignment.bottomRight,
  };
}

/// Capa posicionada del botón flotante de desbloqueo sobre el reproductor.
///
/// Reacciona en vivo a [ServicioPreferencias.configBotonDesbloqueoNotifier],
/// [ServicioPreferencias.configGlassmorphismNotifier] y
/// [ServicioPreferencias.paletaAcentoNotifier] sin provocar reconstrucciones
/// globales en `PantallaReproductor`.
class CapaBotonDesbloqueoFlotante extends StatelessWidget {
  final bool visible;
  final VoidCallback alDesbloquear;
  final ConfigBotonDesbloqueo? configOverride;
  final ConfigGlassmorphism? configGlassOverride;

  const CapaBotonDesbloqueoFlotante({
    super.key,
    required this.visible,
    required this.alDesbloquear,
    this.configOverride,
    this.configGlassOverride,
  });

  Widget _construirPosicion(
    BuildContext context,
    ConfigBotonDesbloqueo config,
  ) {
    final insets = MediaQuery.paddingOf(context);
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);
    const margen = 18.0;

    return Positioned.fill(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          margen + insets.left,
          margen + insets.top,
          margen + insets.right,
          margen + insets.bottom,
        ),
        child: Align(
          alignment: alineacionParaPosicionBotonDesbloqueo(config.posicion),
          child: AnimatedOpacity(
            opacity: visible ? 1.0 : 0.0,
            duration: sinAnimacion
                ? Duration.zero
                : const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            child: IgnorePointer(
              ignoring: !visible,
              child: RepaintBoundary(
                child: BotonDesbloqueoFlotante(
                  config: config,
                  configGlassOverride: configGlassOverride,
                  alDesbloquear: alDesbloquear,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (configOverride != null) {
      return _construirPosicion(context, configOverride!.normalizar());
    }

    return ValueListenableBuilder<ConfigBotonDesbloqueo>(
      valueListenable: ServicioPreferencias.configBotonDesbloqueoNotifier,
      builder: (context, config, _) => _construirPosicion(context, config),
    );
  }
}

/// Botón flotante de desbloqueo con acabado **Glassmorphism UI** (cristal
/// óptico 144 Hz sin `BackdropFilter` sobre el video) y borde luminoso
/// sincronizado en tiempo real con el color de acento elegido en Ajustes.
class BotonDesbloqueoFlotante extends StatelessWidget {
  final ConfigBotonDesbloqueo config;
  final VoidCallback? alDesbloquear;
  final ConfigGlassmorphism? configGlassOverride;

  /// Factor multiplicador adicional para renderizar una miniatura fiel dentro
  /// de la vista previa 16:9 de Ajustes (`1.0` en el reproductor real).
  final double factorPreview;

  const BotonDesbloqueoFlotante({
    super.key,
    required this.config,
    this.alDesbloquear,
    this.configGlassOverride,
    this.factorPreview = 1.0,
  });

  Widget _construirBoton(
    BuildContext context,
    ConfigGlassmorphism configGlass,
    PaletaAcentoApp paleta,
  ) {
    final norm = config.normalizar();
    final escalaEfectiva = norm.escala * factorPreview;
    final esCompacto = !norm.estilo.muestraTexto;
    final glassActivo = configGlass.activoPara(esBotonReproductor: true);

    final acento = paleta.acentoPrimario;
    final acentoIcono = paleta.acentoSecundario;

    // Borde sincronizado con el color de acento elegido por el usuario.
    final opacidadBordeAcento = glassActivo
        ? (0.74 + (configGlass.intensidad * 0.22)).clamp(0.74, 0.96)
        : 0.86;
    final colorBordeAcento = acento.withValues(alpha: opacidadBordeAcento);
    final grosorBorde = (1.3 * factorPreview).clamp(0.95, 1.8);

    // Cristal oscuro con un velo muy sutil del color de acento para integrarlo
    // con el borde luminoso sin perder legibilidad sobre escenas claras.
    final tinteCristal = Color.alphaBlend(
      acento.withValues(alpha: 0.08),
      const Color(0xFF0A0D14),
    );

    final radio = (esCompacto ? 13.0 : 14.0) * escalaEfectiva;
    final borderRadius = BorderRadius.circular(radio);

    final sombras = <BoxShadow>[
      BoxShadow(
        color: acento.withValues(alpha: glassActivo ? 0.22 : 0.14),
        blurRadius: 12 * factorPreview,
        spreadRadius: 0,
      ),
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.45),
        blurRadius: 10 * factorPreview,
        offset: Offset(0, 3 * factorPreview),
      ),
    ];

    final double tamanoIcono = (esCompacto ? 21.0 : 16.5) * escalaEfectiva;
    final double minTap = factorPreview >= 0.95 ? 44.0 : 0.0;

    final Widget contenidoInterno;
    if (esCompacto) {
      final lado = (44.0 * escalaEfectiva).clamp(minTap, 80.0);
      contenidoInterno = SizedBox(
        width: lado,
        height: lado,
        child: Center(
          child: Icon(
            Icons.lock_rounded,
            color: acentoIcono,
            size: tamanoIcono,
          ),
        ),
      );
    } else {
      final badgeLado = 26.0 * escalaEfectiva;
      final padH = 11.0 * escalaEfectiva;
      final padV = 7.5 * escalaEfectiva;
      final espacio = 8.0 * escalaEfectiva;
      final tamanoFuente = 12.8 * escalaEfectiva;

      contenidoInterno = ConstrainedBox(
        constraints: BoxConstraints(minHeight: minTap, minWidth: minTap),
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            padH * 0.85,
            padV,
            padH * 1.15,
            padV,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: acento.withValues(alpha: glassActivo ? 0.20 : 0.16),
                  borderRadius: BorderRadius.circular(8.5 * escalaEfectiva),
                  border: Border.all(
                    color: acento.withValues(alpha: 0.42),
                    width: (0.9 * factorPreview).clamp(0.7, 1.2),
                  ),
                ),
                child: SizedBox(
                  width: badgeLado,
                  height: badgeLado,
                  child: Icon(
                    Icons.lock_rounded,
                    color: acentoIcono,
                    size: tamanoIcono,
                  ),
                ),
              ),
              SizedBox(width: espacio),
              Text(
                'Desbloquear',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: tamanoFuente,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.25,
                  shadows: const [
                    Shadow(
                      color: Color(0xAA000000),
                      offset: Offset(0, 1),
                      blurRadius: 3,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Reflejo especular interno sutil en el borde superior del vidrio para
    // acentuar la sensación de cristal esmerilado manteniendo 0 BackdropFilter.
    final Widget interiorConReflejo = glassActivo
        ? DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.45, 1.0],
                colors: [
                  Colors.white.withValues(
                    alpha: (configGlass.opacidadReflejo * 0.85).clamp(
                      0.06,
                      0.18,
                    ),
                  ),
                  Colors.transparent,
                  acento.withValues(alpha: 0.05),
                ],
              ),
            ),
            child: contenidoInterno,
          )
        : contenidoInterno;

    final Widget cuerpoInteractivo = alDesbloquear != null
        ? Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: alDesbloquear,
              borderRadius: borderRadius,
              splashColor: acento.withValues(alpha: 0.24),
              highlightColor: acento.withValues(alpha: 0.12),
              child: interiorConReflejo,
            ),
          )
        : interiorConReflejo;

    return Tooltip(
      message: 'Desbloquear pantalla',
      child: Semantics(
        button: alDesbloquear != null,
        label: 'Desbloquear pantalla',
        child: SuperficieGlass(
          configOverride: configGlass,
          borderRadius: borderRadius,
          esBotonReproductor: true,
          aislarRepintado: false,
          recortarContenido: false,
          colorTinte: tinteCristal,
          multiplicadorTinte: 0.80,
          colorBorde: colorBordeAcento,
          grosorBorde: grosorBorde,
          colorRespaldo: const Color(0xCC0A0D14),
          bordeRespaldo: Border.all(
            color: colorBordeAcento,
            width: grosorBorde,
          ),
          sombras: sombras,
          child: cuerpoInteractivo,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PaletaAcentoApp>(
      valueListenable: ServicioPreferencias.paletaAcentoNotifier,
      builder: (context, paleta, _) {
        if (configGlassOverride != null) {
          return _construirBoton(context, configGlassOverride!, paleta);
        }
        return ValueListenableBuilder<ConfigGlassmorphism>(
          valueListenable: ServicioPreferencias.configGlassmorphismNotifier,
          builder: (context, configGlass, _) {
            return _construirBoton(context, configGlass, paleta);
          },
        );
      },
    );
  }
}
