import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constantes/colores_app.dart';
import '../../modelos/modelo_capitulo_video.dart';
import 'panel_acoplado_reproductor.dart';

/// Panel adaptativo estilo VLC ("Ir al capítulo...") para explorar y saltar entre
/// capítulos/episodios incrustados en los metadatos del video sin tapar el centro.
///
/// - En horizontal: se acopla al lateral derecho (`268–332 px`).
/// - En vertical: se despliega como hoja compacta inferior.
class ModalCapitulos extends StatefulWidget {
  final List<CapituloVideo> capitulos;
  final int indiceActual;
  final ValueChanged<CapituloVideo> alSeleccionarCapitulo;

  const ModalCapitulos({
    super.key,
    required this.capitulos,
    required this.indiceActual,
    required this.alSeleccionarCapitulo,
  });

  /// Muestra el panel de capítulos acoplado al borde derecho (horizontal) o inferior (vertical).
  static Future<void> mostrar(
    BuildContext context, {
    required List<CapituloVideo> capitulos,
    required int indiceActual,
    required ValueChanged<CapituloVideo> alSeleccionarCapitulo,
  }) {
    return PanelAcopladoReproductor.mostrar<void>(
      context,
      barrierLabel: 'Cerrar capítulos',
      barrierColor: Colors.black.withValues(alpha: 0.18),
      builder: (_) => ModalCapitulos(
        capitulos: capitulos,
        indiceActual: indiceActual,
        alSeleccionarCapitulo: alSeleccionarCapitulo,
      ),
    );
  }

  @override
  State<ModalCapitulos> createState() => _ModalCapitulosState();
}

class _ModalCapitulosState extends State<ModalCapitulos> {
  static const double _alturaEstimadaFila = 54.0;
  late final ScrollController _controladorScroll;

  @override
  void initState() {
    super.initState();
    final indiceInicial = widget.indiceActual.clamp(
      0,
      widget.capitulos.isEmpty ? 0 : widget.capitulos.length - 1,
    );
    _controladorScroll = ScrollController(
      initialScrollOffset: indiceInicial > 2
          ? (indiceInicial - 1) * _alturaEstimadaFila
          : 0.0,
    );
  }

  @override
  void dispose() {
    _controladorScroll.dispose();
    super.dispose();
  }

  void _seleccionarYCerrar(CapituloVideo capitulo) {
    unawaited(HapticFeedback.selectionClick());
    Navigator.of(context).pop();
    widget.alSeleccionarCapitulo(capitulo);
  }

  @override
  Widget build(BuildContext context) {
    final esHorizontal = PanelAcopladoReproductor.esHorizontal(context);
    final capitulos = widget.capitulos;
    final indiceActual = widget.indiceActual;
    final hayCapitulos = capitulos.isNotEmpty;
    final hayAnterior = hayCapitulos && indiceActual > 0;
    final haySiguiente = hayCapitulos && (indiceActual + 1) < capitulos.length;

    final subtitulo = capitulos.isNotEmpty
        ? '${capitulos.length} ${capitulos.length == 1 ? 'episodio o parte' : 'episodios o partes'}'
        : null;

    return PanelAcopladoReproductor(
      factorAnchoHorizontal: 0.38,
      minAnchoHorizontal: 268.0,
      maxAnchoHorizontal: 332.0,
      factorAltoVertical: 0.58,
      minAltoVertical: 260.0,
      maxAltoVertical: 460.0,
      child: Column(
        mainAxisSize: esHorizontal ? MainAxisSize.max : MainAxisSize.min,
        children: [
          EncabezadoPanelAcoplado(
            icono: Icons.bookmarks_rounded,
            titulo: 'Ir al capítulo...',
            subtitulo: subtitulo,
          ),
          Divider(
            height: 1,
            thickness: 0.8,
            color: Colors.white.withValues(alpha: 0.10),
          ),
          if (!hayCapitulos)
            const Flexible(child: _EstadoVacioCapitulos())
          else ...[
            if (esHorizontal)
              Expanded(
                child: _construirListaCapitulos(
                  capitulos,
                  indiceActual,
                  shrinkWrap: false,
                ),
              )
            else
              Flexible(
                child: _construirListaCapitulos(
                  capitulos,
                  indiceActual,
                  shrinkWrap: true,
                ),
              ),
            Divider(
              height: 1,
              thickness: 0.8,
              color: Colors.white.withValues(alpha: 0.10),
            ),
            _BarraNavegacionCapitulos(
              indiceActual: indiceActual,
              totalCapitulos: capitulos.length,
              hayAnterior: hayAnterior,
              haySiguiente: haySiguiente,
              alIrAnterior: hayAnterior
                  ? () => _seleccionarYCerrar(capitulos[indiceActual - 1])
                  : null,
              alIrSiguiente: haySiguiente
                  ? () => _seleccionarYCerrar(
                      capitulos[indiceActual < 0 ? 0 : indiceActual + 1],
                    )
                  : null,
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirListaCapitulos(
    List<CapituloVideo> capitulos,
    int indiceActual, {
    required bool shrinkWrap,
  }) {
    return ListView.builder(
      controller: _controladorScroll,
      shrinkWrap: shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      itemCount: capitulos.length,
      itemBuilder: (ctx, i) {
        final cap = capitulos[i];
        return _FilaCapitulo(
          key: ValueKey(cap.indice),
          capitulo: cap,
          esActual: i == indiceActual,
          alPresionar: () => _seleccionarYCerrar(cap),
        );
      },
    );
  }
}

class _FilaCapitulo extends StatelessWidget {
  final CapituloVideo capitulo;
  final bool esActual;
  final VoidCallback alPresionar;

  const _FilaCapitulo({
    super.key,
    required this.capitulo,
    required this.esActual,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: alPresionar,
          child: Ink(
            decoration: BoxDecoration(
              color: esActual
                  ? ColoresApp.acentoPrimario.withValues(alpha: 0.20)
                  : Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: esActual
                    ? ColoresApp.acentoPrimario.withValues(alpha: 0.68)
                    : Colors.white.withValues(alpha: 0.07),
                width: esActual ? 1.15 : 0.8,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      child: esActual
                          ? const Icon(
                              Icons.play_arrow_rounded,
                              color: ColoresApp.acentoPrimario,
                              size: 19,
                            )
                          : Text(
                              '${capitulo.indice + 1}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: ColoresApp.textoSecundario,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        capitulo.titulo,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: esActual
                              ? Colors.white
                              : ColoresApp.textoPrincipal,
                          fontSize: 13,
                          fontWeight: esActual
                              ? FontWeight.bold
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: esActual
                            ? ColoresApp.acentoPrimario.withValues(alpha: 0.30)
                            : Colors.black.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        capitulo.tiempoLegible,
                        style: TextStyle(
                          color: esActual
                              ? Colors.white
                              : ColoresApp.textoSecundario,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarraNavegacionCapitulos extends StatelessWidget {
  final int indiceActual;
  final int totalCapitulos;
  final bool hayAnterior;
  final bool haySiguiente;
  final VoidCallback? alIrAnterior;
  final VoidCallback? alIrSiguiente;

  const _BarraNavegacionCapitulos({
    required this.indiceActual,
    required this.totalCapitulos,
    required this.hayAnterior,
    required this.haySiguiente,
    this.alIrAnterior,
    this.alIrSiguiente,
  });

  @override
  Widget build(BuildContext context) {
    final textoEstado = indiceActual >= 0
        ? '${indiceActual + 1} / $totalCapitulos'
        : '— / $totalCapitulos';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: alIrAnterior,
              icon: const Icon(Icons.skip_previous_rounded, size: 17),
              label: const Text(
                'Anterior',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: hayAnterior ? Colors.white : Colors.white24,
                side: BorderSide(
                  color: hayAnterior
                      ? Colors.white.withValues(alpha: 0.22)
                      : Colors.white.withValues(alpha: 0.08),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              textoEstado,
              style: const TextStyle(
                color: ColoresApp.textoSecundario,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: alIrSiguiente,
              icon: const Icon(Icons.skip_next_rounded, size: 17),
              label: const Text(
                'Siguiente',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: haySiguiente
                    ? ColoresApp.acentoPrimario
                    : Colors.white.withValues(alpha: 0.08),
                foregroundColor: haySiguiente ? Colors.white : Colors.white24,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EstadoVacioCapitulos extends StatelessWidget {
  const _EstadoVacioCapitulos();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.bookmarks_outlined,
            color: Colors.white.withValues(alpha: 0.35),
            size: 36,
          ),
          const SizedBox(height: 10),
          const Text(
            'Sin capítulos disponibles',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Este archivo de video no contiene marcadores de episodios o capítulos en sus metadatos.',
            textAlign: TextAlign.center,
            style: TextStyle(color: ColoresApp.textoSecundario, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
