import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../constantes/colores_app.dart';
import '../../modelos/modelo_aviso_siguiente_video.dart';
import '../../modelos/modelo_config_boton_desbloqueo.dart';
import '../../modelos/modelo_config_fondo_difuminado.dart';
import '../../modelos/modelo_config_glassmorphism.dart';
import '../../modelos/modelo_opciones_reproduccion.dart';
import '../../modelos/modelo_orden_videos.dart';
import '../../modelos/modelo_paleta_acento.dart';
import '../../servicios/servicio_preferencias.dart';
import '../../widgets/dialogo_color_acento.dart';
import '../../widgets/modal_aviso_siguiente_video.dart';
import '../../widgets/modal_boton_desbloqueo.dart';
import '../../widgets/modal_fondo_difuminado.dart';
import '../../widgets/modal_glassmorphism.dart';

/// Pestaña dedicada de Ajustes en la barra de navegación inferior.
/// Centraliza la configuración del reproductor, la biblioteca y las actualizaciones.
class PestanaAjustes extends StatefulWidget {
  final VoidCallback alElegirOrdenPredeterminado;
  final VoidCallback alCalibrarOpacidadPaneles;
  final VoidCallback alBuscarActualizaciones;

  const PestanaAjustes({
    super.key,
    required this.alElegirOrdenPredeterminado,
    required this.alCalibrarOpacidadPaneles,
    required this.alBuscarActualizaciones,
  });

  @override
  State<PestanaAjustes> createState() => PestanaAjustesState();
}

class PestanaAjustesState extends State<PestanaAjustes>
    with AutomaticKeepAliveClientMixin {
  final ScrollController _controladorScroll = ScrollController();
  String? _versionApp;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    unawaited(_cargarVersionApp());
  }

  Future<void> _cargarVersionApp() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      if (info.version.isNotEmpty) {
        setState(() {
          _versionApp = info.version;
        });
      }
    } catch (_) {}
  }

  /// Desplaza suavemente la lista de ajustes al inicio al tocar la pestaña activa.
  void irAlInicio() {
    if (_controladorScroll.hasClients && _controladorScroll.offset > 0) {
      unawaited(
        _controladorScroll.animateTo(
          0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  @override
  void dispose() {
    _controladorScroll.dispose();
    super.dispose();
  }

  static const int _totalElementos = 25;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // Suscribirse al tema activo para repintar en vivo al cambiar el color de acento
    Theme.of(context);

    // ListView.builder perezoso: monta únicamente las filas visibles en pantalla
    // al deslizar hacia Ajustes (cero picos de frame por construir 20 filas a la vez).
    return ListView.builder(
      controller: _controladorScroll,
      cacheExtent: 320,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: EdgeInsetsDirectional.fromSTEB(
        16,
        16,
        16,
        96 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: _totalElementos,
      itemBuilder: _construirElementoAjuste,
    );
  }

  Widget _construirElementoAjuste(BuildContext context, int index) {
    return switch (index) {
      // ── APARIENCIA ──
      0 => const Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: _EncabezadoSeccionAjustes(titulo: 'Apariencia'),
      ),
      1 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.primero,
        child: ValueListenableBuilder<PaletaAcentoApp>(
          valueListenable: ServicioPreferencias.paletaAcentoNotifier,
          builder: (context, paleta, _) {
            return _FilaColorAcentoAjuste(
              paleta: paleta,
              alPresionar: () {
                unawaited(HapticFeedback.selectionClick());
                unawaited(DialogoColorAcento.mostrar(context));
              },
            );
          },
        ),
      ),
      2 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.ultimo,
        child: ValueListenableBuilder<ConfigGlassmorphism>(
          valueListenable: ServicioPreferencias.configGlassmorphismNotifier,
          builder: (context, configGlass, _) {
            final modoRendimiento = configGlass.desenfoqueRealGpu
                ? 'Blur GPU'
                : '144 Hz';
            final subtitulo = !configGlass.activo
                ? 'Desactivado · Sin efecto de cristal'
                : configGlass.aplicarEnBotonesReproductor
                ? 'Activo ($modoRendimiento) · ${configGlass.etiquetaNivel} (${configGlass.porcentaje}%) · Barra y botones'
                : 'Activo ($modoRendimiento) · ${configGlass.etiquetaNivel} (${configGlass.porcentaje}%) · Solo barra y mini-reproductor';
            return _FilaAccionAjuste(
              icono: Icons.blur_circular_rounded,
              titulo: 'Glassmorphism UI',
              subtitulo: subtitulo,
              etiquetaValor: configGlass.resumenCorto,
              alPresionar: () {
                unawaited(HapticFeedback.selectionClick());
                unawaited(ModalGlassmorphism.mostrar(context));
              },
            );
          },
        ),
      ),

      // ── REPRODUCTOR · AUDIO Y SUBTÍTULOS ──
      3 => const Padding(
        padding: EdgeInsets.only(top: 20, bottom: 8),
        child: _EncabezadoSeccionAjustes(
          titulo: 'Reproductor · Audio y Subtítulos',
        ),
      ),
      4 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.primero,
        child: ValueListenableBuilder<bool>(
          valueListenable: ServicioPreferencias.estilizadoSubtitulosNotifier,
          builder: (context, activo, _) {
            return _FilaInterruptorAjuste(
              icono: Icons.text_fields_rounded,
              titulo: 'Estilizado de subtítulos en vivo',
              subtitulo:
                  'Permite ajustar tamaño, altura, color, fondo y contorno desde el panel de subtítulos',
              valor: activo,
              alCambiar: (nuevoValor) {
                unawaited(HapticFeedback.selectionClick());
                unawaited(
                  ServicioPreferencias.guardarEstilizadoSubtitulos(nuevoValor),
                );
              },
            );
          },
        ),
      ),
      5 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.ultimo,
        child: ValueListenableBuilder<bool>(
          valueListenable: ServicioPreferencias.modoNocheAudioNotifier,
          builder: (context, activo, _) {
            return _FilaInterruptorAjuste(
              icono: Icons.nightlight_round,
              titulo: 'Modo Noche de audio',
              subtitulo:
                  'Suaviza graves/explosiones y realza diálogos bajos para ver de noche sin distorsión',
              valor: activo,
              alCambiar: (nuevoValor) {
                unawaited(HapticFeedback.selectionClick());
                unawaited(
                  ServicioPreferencias.guardarModoNocheAudio(nuevoValor),
                );
              },
            );
          },
        ),
      ),

      // ── REPRODUCTOR · INTERFAZ Y CONTROLES ──
      6 => const Padding(
        padding: EdgeInsets.only(top: 20, bottom: 8),
        child: _EncabezadoSeccionAjustes(
          titulo: 'Reproductor · Interfaz y Controles',
        ),
      ),
      7 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.primero,
        child: ValueListenableBuilder<EstiloControlesReproductor>(
          valueListenable:
              ServicioPreferencias.estiloControlesReproductorNotifier,
          builder: (context, estiloActual, _) {
            return _SelectorEstiloControlesAjuste(
              estiloActual: estiloActual,
              alSeleccionar: (nuevoEstilo) {
                if (nuevoEstilo == estiloActual) return;
                unawaited(HapticFeedback.selectionClick());
                unawaited(
                  ServicioPreferencias.guardarEstiloControlesReproductor(
                    nuevoEstilo,
                  ),
                );
              },
            );
          },
        ),
      ),
      8 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.medio,
        child: ValueListenableBuilder<ConfigFondoDifuminado>(
          valueListenable: ServicioPreferencias.configFondoDifuminadoNotifier,
          builder: (context, configFondo, _) {
            return _FilaAccionAjuste(
              icono: Icons.blur_on_rounded,
              titulo: 'Fondo difuminado (Modo Ambiente)',
              subtitulo: configFondo.activo
                  ? 'Activo · ${configFondo.etiquetaNivel} (${configFondo.porcentaje}%) en horizontal y vertical'
                  : 'Desactivado · Toca para activar y ajustar la intensidad del desenfoque',
              etiquetaValor: configFondo.resumenCorto,
              alPresionar: () {
                unawaited(HapticFeedback.selectionClick());
                unawaited(ModalFondoDifuminado.mostrar(context));
              },
            );
          },
        ),
      ),
      9 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.medio,
        child: ValueListenableBuilder<TamanoMiniReproductor>(
          valueListenable: ServicioPreferencias.tamanoMiniReproductorNotifier,
          builder: (context, tamanoActual, _) {
            return _SelectorTamanoMiniReproductorAjuste(
              tamanoActual: tamanoActual,
              alSeleccionar: (nuevoTamano) {
                if (nuevoTamano == tamanoActual) return;
                unawaited(HapticFeedback.selectionClick());
                unawaited(
                  ServicioPreferencias.guardarTamanoMiniReproductor(
                    nuevoTamano,
                  ),
                );
              },
            );
          },
        ),
      ),
      10 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.medio,
        child: ValueListenableBuilder<bool>(
          valueListenable: ServicioPreferencias.controlesEnLineaPanelNotifier,
          builder: (context, activo, _) {
            return _FilaInterruptorAjuste(
              icono: Icons.tune_rounded,
              titulo: 'Controles rápidos en línea',
              subtitulo:
                  'Muestra chips de velocidad, boost y Modo Noche directamente dentro del panel lateral',
              valor: activo,
              alCambiar: (nuevoValor) {
                unawaited(HapticFeedback.selectionClick());
                unawaited(
                  ServicioPreferencias.guardarControlesEnLineaPanel(nuevoValor),
                );
              },
            );
          },
        ),
      ),
      11 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.medio,
        child: ValueListenableBuilder<bool>(
          valueListenable: ServicioPreferencias.badgesEstadoHudNotifier,
          builder: (context, activo, _) {
            return _FilaInterruptorAjuste(
              icono: Icons.label_important_outline_rounded,
              titulo: 'Insignias de estado en el HUD',
              subtitulo:
                  'Muestra etiquetas rápidas cuando velocidad, boost, Modo Noche, bucle A-B o zoom están activos',
              valor: activo,
              alCambiar: (nuevoValor) {
                unawaited(HapticFeedback.selectionClick());
                unawaited(
                  ServicioPreferencias.guardarBadgesEstadoHud(nuevoValor),
                );
              },
            );
          },
        ),
      ),
      12 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.medio,
        child: ValueListenableBuilder<bool>(
          valueListenable: ServicioPreferencias.horaYBateriaHudNotifier,
          builder: (context, activo, _) {
            return _FilaInterruptorAjuste(
              icono: Icons.battery_std_rounded,
              titulo: 'Hora y batería en pantalla completa',
              subtitulo:
                  'Muestra discretamente la hora actual y el nivel de batería en la barra superior horizontal',
              valor: activo,
              alCambiar: (nuevoValor) {
                unawaited(HapticFeedback.selectionClick());
                unawaited(
                  ServicioPreferencias.guardarHoraYBateriaHud(nuevoValor),
                );
              },
            );
          },
        ),
      ),
      13 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.medio,
        child: ValueListenableBuilder<bool>(
          valueListenable: ServicioPreferencias.busquedaFinaScrubberNotifier,
          builder: (context, activo, _) {
            return _FilaInterruptorAjuste(
              icono: Icons.linear_scale_rounded,
              titulo: 'Búsqueda fina en línea de tiempo',
              subtitulo:
                  'Desliza hacia arriba al arrastrar la barra de progreso para buscar con precisión en videos largos',
              valor: activo,
              alCambiar: (nuevoValor) {
                unawaited(HapticFeedback.selectionClick());
                unawaited(
                  ServicioPreferencias.guardarBusquedaFinaScrubber(nuevoValor),
                );
              },
            );
          },
        ),
      ),
      14 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.medio,
        child: ValueListenableBuilder<bool>(
          valueListenable: ServicioPreferencias.mostrarCapituloEnBarraNotifier,
          builder: (context, activo, _) {
            return _FilaInterruptorAjuste(
              icono: Icons.bookmarks_rounded,
              titulo: 'Capítulo actual sobre la barra',
              subtitulo:
                  'Muestra el nombre del capítulo en curso sobre el scrubber para abrir la lista con un toque',
              valor: activo,
              alCambiar: (nuevoValor) {
                unawaited(HapticFeedback.selectionClick());
                unawaited(
                  ServicioPreferencias.guardarMostrarCapituloEnBarra(
                    nuevoValor,
                  ),
                );
              },
            );
          },
        ),
      ),
      15 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.medio,
        child: ValueListenableBuilder<bool>(
          valueListenable: ServicioPreferencias.mostrarTiempoRestanteNotifier,
          builder: (context, activo, _) {
            return _FilaInterruptorAjuste(
              icono: Icons.schedule_rounded,
              titulo: 'Mostrar tiempo restante',
              subtitulo:
                  'Alterna entre tiempo restante (-04:12) y duración total; también puedes tocar el reloj en el reproductor',
              valor: activo,
              alCambiar: (nuevoValor) {
                unawaited(HapticFeedback.selectionClick());
                unawaited(
                  ServicioPreferencias.guardarMostrarTiempoRestante(nuevoValor),
                );
              },
            );
          },
        ),
      ),
      16 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.medio,
        child: ValueListenableBuilder<bool>(
          valueListenable: ServicioPreferencias.carruselMasVideosNotifier,
          builder: (context, activo, _) {
            return _FilaInterruptorAjuste(
              icono: Icons.view_carousel_rounded,
              titulo: 'Carrusel "Más videos"',
              subtitulo:
                  'Abre un carrusel compacto al deslizar desde abajo hacia arriba o al tocar el botón de lista de videos en el reproductor',
              valor: activo,
              alCambiar: (nuevoValor) {
                unawaited(HapticFeedback.selectionClick());
                unawaited(
                  ServicioPreferencias.guardarCarruselMasVideos(nuevoValor),
                );
              },
            );
          },
        ),
      ),
      17 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.medio,
        child: ValueListenableBuilder<ConfigAvisoSiguienteVideo>(
          valueListenable: ServicioPreferencias.configAvisoSiguienteNotifier,
          builder: (context, configAviso, _) {
            return _FilaAccionAjuste(
              icono: Icons.next_plan_outlined,
              titulo: 'Aviso "A continuación"',
              subtitulo: configAviso.activo
                  ? '${configAviso.posicion.etiqueta} · ${configAviso.etiquetaDuracionTotal} (${configAviso.etiquetaSegundosPorFrame}/frame)'
                  : 'Desactivado · Toca para configurar la vista previa del siguiente video',
              etiquetaValor: configAviso.resumenCorto,
              alPresionar: () {
                unawaited(HapticFeedback.selectionClick());
                unawaited(ModalAvisoSiguienteVideo.mostrar(context));
              },
            );
          },
        ),
      ),
      18 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.medio,
        child: ValueListenableBuilder<ConfigBotonDesbloqueo>(
          valueListenable: ServicioPreferencias.configBotonDesbloqueoNotifier,
          builder: (context, configDesbloqueo, _) {
            return _FilaAccionAjuste(
              icono: Icons.lock_open_rounded,
              titulo: 'Botón de desbloqueo',
              subtitulo: configDesbloqueo.resumenDetalle,
              etiquetaValor: configDesbloqueo.resumenCorto,
              alPresionar: () {
                unawaited(HapticFeedback.selectionClick());
                unawaited(ModalBotonDesbloqueo.mostrar(context));
              },
            );
          },
        ),
      ),
      19 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.ultimo,
        child: ValueListenableBuilder<double>(
          valueListenable: ServicioPreferencias.opacidadPanelesNotifier,
          builder: (context, opacidad, _) {
            final porcentaje = (opacidad * 100).round();
            return _FilaAccionAjuste(
              icono: Icons.opacity_rounded,
              titulo: 'Opacidad de paneles',
              subtitulo:
                  'Calibra la transparencia de opciones, playlist y carrusel sobre el video',
              etiquetaValor: '$porcentaje%',
              alPresionar: () {
                unawaited(HapticFeedback.selectionClick());
                widget.alCalibrarOpacidadPaneles();
              },
            );
          },
        ),
      ),

      // ── BIBLIOTECA ──
      20 => const Padding(
        padding: EdgeInsets.only(top: 20, bottom: 8),
        child: _EncabezadoSeccionAjustes(titulo: 'Biblioteca'),
      ),
      21 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.primero,
        child: ValueListenableBuilder<bool>(
          valueListenable: ServicioPreferencias.barraIndiceAlfabeticoNotifier,
          builder: (context, activo, _) {
            return _FilaInterruptorAjuste(
              icono: Icons.sort_by_alpha_rounded,
              titulo: 'Barra de índice alfabético (A–Z)',
              subtitulo:
                  'Añade una barra lateral deslizable en Videos y Carpetas para localizar archivos por letra inicial',
              valor: activo,
              alCambiar: (nuevoValor) {
                unawaited(HapticFeedback.selectionClick());
                unawaited(
                  ServicioPreferencias.guardarBarraIndiceAlfabetico(nuevoValor),
                );
              },
            );
          },
        ),
      ),
      22 => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.ultimo,
        child: ValueListenableBuilder<CriterioOrdenVideos>(
          valueListenable: ServicioPreferencias.criterioOrdenNotifier,
          builder: (context, criterio, _) {
            return _FilaAccionAjuste(
              icono: Icons.sort_rounded,
              titulo: 'Orden predeterminado',
              subtitulo: criterio.etiqueta,
              alPresionar: () {
                unawaited(HapticFeedback.selectionClick());
                widget.alElegirOrdenPredeterminado();
              },
            );
          },
        ),
      ),

      // ── APLICACIÓN ──
      23 => const Padding(
        padding: EdgeInsets.only(top: 20, bottom: 8),
        child: _EncabezadoSeccionAjustes(titulo: 'Aplicación'),
      ),
      _ => _ContenedorFilaGrupoAjuste(
        posicion: _PosicionEnGrupo.unico,
        child: _FilaAccionAjuste(
          icono: Icons.system_update_rounded,
          titulo: 'Buscar actualizaciones',
          subtitulo: _versionApp != null
              ? 'Versión instalada v$_versionApp · GitHub Releases'
              : 'Comprobar si hay una nueva versión disponible',
          alPresionar: () {
            unawaited(HapticFeedback.selectionClick());
            widget.alBuscarActualizaciones();
          },
        ),
      ),
    };
  }
}

enum _PosicionEnGrupo { unico, primero, medio, ultimo }

class _ContenedorFilaGrupoAjuste extends StatelessWidget {
  final _PosicionEnGrupo posicion;
  final Widget child;

  const _ContenedorFilaGrupoAjuste({
    required this.posicion,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final BorderRadius borderRadius = switch (posicion) {
      _PosicionEnGrupo.unico => const BorderRadius.all(Radius.circular(14)),
      _PosicionEnGrupo.primero => const BorderRadius.vertical(
        top: Radius.circular(14),
      ),
      _PosicionEnGrupo.medio => BorderRadius.zero,
      _PosicionEnGrupo.ultimo => const BorderRadius.vertical(
        bottom: Radius.circular(14),
      ),
    };

    const borde = BorderSide(color: ColoresApp.bordeSutil, width: 1);
    final Border border = switch (posicion) {
      _PosicionEnGrupo.unico => const Border.fromBorderSide(borde),
      _PosicionEnGrupo.primero => const Border(
        top: borde,
        left: borde,
        right: borde,
      ),
      _PosicionEnGrupo.medio => const Border(left: borde, right: borde),
      _PosicionEnGrupo.ultimo => const Border(
        bottom: borde,
        left: borde,
        right: borde,
      ),
    };

    final mostrarDivisorInferior =
        posicion == _PosicionEnGrupo.primero ||
        posicion == _PosicionEnGrupo.medio;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: ColoresApp.fondoTarjeta,
        borderRadius: borderRadius,
        border: border,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          child,
          if (mostrarDivisorInferior) const _DivisorAjustes(),
        ],
      ),
    );
  }
}

class _EncabezadoSeccionAjustes extends StatelessWidget {
  final String titulo;

  const _EncabezadoSeccionAjustes({required this.titulo});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4),
      child: Text(
        titulo.toUpperCase(),
        style: const TextStyle(
          color: ColoresApp.textoSecundario,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _DivisorAjustes extends StatelessWidget {
  const _DivisorAjustes();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      thickness: 0.8,
      indent: 58,
      endIndent: 14,
      color: ColoresApp.bordeSutil,
    );
  }
}

class _IconoAjuste extends StatelessWidget {
  final IconData icono;

  const _IconoAjuste({required this.icono});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ColoresApp.acentoPrimario.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: SizedBox(
        width: 36,
        height: 36,
        child: Icon(
          icono,
          color: ColoresApp.acentoPrimario,
          size: 20,
        ),
      ),
    );
  }
}

class _FilaInterruptorAjuste extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String subtitulo;
  final bool valor;
  final ValueChanged<bool> alCambiar;

  const _FilaInterruptorAjuste({
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.valor,
    required this.alCambiar,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: valor,
      label: titulo,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => alCambiar(!valor),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _IconoAjuste(icono: icono),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        titulo,
                        style: const TextStyle(
                          color: ColoresApp.textoPrincipal,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitulo,
                        style: const TextStyle(
                          color: ColoresApp.textoSecundario,
                          fontSize: 12,
                          height: 1.32,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Switch(
                  value: valor,
                  activeThumbColor: ColoresApp.acentoPrimario,
                  activeTrackColor: ColoresApp.acentoPrimario.withValues(
                    alpha: 0.35,
                  ),
                  inactiveThumbColor: ColoresApp.textoSecundario,
                  inactiveTrackColor: ColoresApp.fondoSecundario,
                  onChanged: alCambiar,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilaColorAcentoAjuste extends StatelessWidget {
  final PaletaAcentoApp paleta;
  final VoidCallback alPresionar;

  const _FilaColorAcentoAjuste({
    required this.paleta,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Color de acento: ${paleta.nombre}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: alPresionar,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
              child: Row(
                children: [
                  const _IconoAjuste(icono: Icons.palette_rounded),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Color de acento',
                          style: TextStyle(
                            color: ColoresApp.textoPrincipal,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${paleta.nombre} · ${paleta.descripcion}',
                          style: const TextStyle(
                            color: ColoresApp.textoSecundario,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: paleta.acentoPrimario.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: paleta.acentoPrimario.withValues(alpha: 0.45),
                        width: 0.9,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: paleta.acentoPrimario,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                                width: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            paleta.nombre.split(' ').first,
                            style: TextStyle(
                              color: paleta.acentoSecundario,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: ColoresApp.textoAtenuado,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilaAccionAjuste extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String subtitulo;
  final String? etiquetaValor;
  final VoidCallback alPresionar;

  const _FilaAccionAjuste({
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    this.etiquetaValor,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: titulo,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: alPresionar,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
              child: Row(
                children: [
                  _IconoAjuste(icono: icono),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          titulo,
                          style: const TextStyle(
                            color: ColoresApp.textoPrincipal,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitulo,
                          style: const TextStyle(
                            color: ColoresApp.textoSecundario,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (etiquetaValor != null) ...[
                    const SizedBox(width: 8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: ColoresApp.acentoPrimario.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: ColoresApp.acentoPrimario.withValues(
                            alpha: 0.4,
                          ),
                          width: 0.8,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        child: Text(
                          etiquetaValor!,
                          style: const TextStyle(
                            color: ColoresApp.textoPrincipal,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: ColoresApp.textoAtenuado,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
  }
}

/// Selector segmentado de 3 modos para el HUD del reproductor:
/// Estándar (actual por defecto), Minimalista (ultra-limpio) y Lateral (cápsula lateral).
class _SelectorEstiloControlesAjuste extends StatelessWidget {
  final EstiloControlesReproductor estiloActual;
  final ValueChanged<EstiloControlesReproductor> alSeleccionar;

  const _SelectorEstiloControlesAjuste({
    required this.estiloActual,
    required this.alSeleccionar,
  });

  IconData _iconoParaEstilo(EstiloControlesReproductor estilo) =>
      switch (estilo) {
        EstiloControlesReproductor.estandar => Icons.dashboard_rounded,
        EstiloControlesReproductor.minimalista => Icons.crop_free_rounded,
        EstiloControlesReproductor.minimalistaLateral =>
          Icons.view_sidebar_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);
    final duracion = sinAnimacion
        ? Duration.zero
        : const Duration(milliseconds: 160);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const _IconoAjuste(icono: Icons.view_compact_alt_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Estilo de controles del reproductor',
                      style: TextStyle(
                        color: ColoresApp.textoPrincipal,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      estiloActual.descripcion,
                      style: const TextStyle(
                        color: ColoresApp.textoSecundario,
                        fontSize: 12,
                        height: 1.32,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: BoxDecoration(
              color: ColoresApp.fondoSecundario,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: ColoresApp.bordeSutil, width: 0.9),
            ),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Row(
                children: [
                  for (final estilo in EstiloControlesReproductor.values) ...[
                    if (estilo.index > 0) const SizedBox(width: 3),
                    Expanded(
                      child: _SegmentoEstiloControl(
                        icono: _iconoParaEstilo(estilo),
                        etiqueta: estilo.etiqueta,
                        seleccionado: estilo == estiloActual,
                        duracion: duracion,
                        alPresionar: () => alSeleccionar(estilo),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentoEstiloControl extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final bool seleccionado;
  final Duration duracion;
  final VoidCallback alPresionar;

  const _SegmentoEstiloControl({
    required this.icono,
    required this.etiqueta,
    required this.seleccionado,
    required this.duracion,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: seleccionado,
      label: 'Estilo de controles $etiqueta',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: alPresionar,
          borderRadius: BorderRadius.circular(8.5),
          child: AnimatedContainer(
            duration: duracion,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 38),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            decoration: BoxDecoration(
              color: seleccionado
                  ? ColoresApp.acentoPrimario.withValues(alpha: 0.20)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8.5),
              border: Border.all(
                color: seleccionado
                    ? ColoresApp.acentoPrimario.withValues(alpha: 0.72)
                    : Colors.transparent,
                width: 1.0,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icono,
                  size: 15,
                  color: seleccionado
                      ? ColoresApp.acentoPrimario
                      : ColoresApp.textoSecundario,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    etiqueta,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: seleccionado
                          ? ColoresApp.textoPrincipal
                          : ColoresApp.textoSecundario,
                      fontSize: 12,
                      fontWeight:
                          seleccionado ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Selector segmentado de 4 tamaños para el mini-reproductor flotante in-app.
/// Permite probar en vivo Compacto, Mediano, Grande y Extra grande.
class _SelectorTamanoMiniReproductorAjuste extends StatelessWidget {
  final TamanoMiniReproductor tamanoActual;
  final ValueChanged<TamanoMiniReproductor> alSeleccionar;

  const _SelectorTamanoMiniReproductorAjuste({
    required this.tamanoActual,
    required this.alSeleccionar,
  });

  @override
  Widget build(BuildContext context) {
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);
    final duracion = sinAnimacion
        ? Duration.zero
        : const Duration(milliseconds: 160);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const _IconoAjuste(icono: Icons.picture_in_picture_alt_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Tamaño del mini-reproductor',
                      style: TextStyle(
                        color: ColoresApp.textoPrincipal,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tamanoActual.descripcion,
                      style: const TextStyle(
                        color: ColoresApp.textoSecundario,
                        fontSize: 12,
                        height: 1.32,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: BoxDecoration(
              color: ColoresApp.fondoSecundario,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: ColoresApp.bordeSutil, width: 0.9),
            ),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Row(
                children: [
                  for (final tamano in TamanoMiniReproductor.values) ...[
                    if (tamano.index > 0) const SizedBox(width: 3),
                    Expanded(
                      child: _SegmentoTamanoMini(
                        etiqueta: tamano.etiquetaCorta,
                        alturaLabel: '${tamano.alturaTarjeta.round()}px',
                        seleccionado: tamano == tamanoActual,
                        duracion: duracion,
                        alPresionar: () => alSeleccionar(tamano),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentoTamanoMini extends StatelessWidget {
  final String etiqueta;
  final String alturaLabel;
  final bool seleccionado;
  final Duration duracion;
  final VoidCallback alPresionar;

  const _SegmentoTamanoMini({
    required this.etiqueta,
    required this.alturaLabel,
    required this.seleccionado,
    required this.duracion,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: seleccionado,
      label: 'Tamaño de mini-reproductor $etiqueta ($alturaLabel)',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: alPresionar,
          borderRadius: BorderRadius.circular(8.5),
          child: AnimatedContainer(
            duration: duracion,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 42),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            decoration: BoxDecoration(
              color: seleccionado
                  ? ColoresApp.acentoPrimario.withValues(alpha: 0.20)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8.5),
              border: Border.all(
                color: seleccionado
                    ? ColoresApp.acentoPrimario.withValues(alpha: 0.72)
                    : Colors.transparent,
                width: 1.0,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  etiqueta,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: seleccionado
                        ? ColoresApp.textoPrincipal
                        : ColoresApp.textoSecundario,
                    fontSize: 11.5,
                    fontWeight:
                        seleccionado ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  alturaLabel,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: seleccionado
                        ? ColoresApp.acentoPrimario
                        : ColoresApp.textoAtenuado,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
