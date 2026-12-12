import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Instantánea ligera del estado de batería del dispositivo para el HUD inmersivo.
final class EstadoBateriaDispositivo {
  /// Nivel porcentual en `0..100`, o `null` si la plataforma no expone batería.
  final int? porcentaje;

  /// `true` si el dispositivo está conectado al cargador o con carga completa.
  final bool cargando;

  const EstadoBateriaDispositivo({
    required this.porcentaje,
    this.cargando = false,
  });

  static const EstadoBateriaDispositivo desconocido = EstadoBateriaDispositivo(
    porcentaje: null,
  );

  bool get disponible => porcentaje != null;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EstadoBateriaDispositivo &&
            other.porcentaje == porcentaje &&
            other.cargando == cargando);
  }

  @override
  int get hashCode => Object.hash(porcentaje, cargando);
}

/// Canal nativo ultraligero para leer la batería real en Android sin dependencias extra.
abstract final class ServicioSistemaHud {
  static const MethodChannel _canal = MethodChannel(
    'com.example.reproductormp4/sistema',
  );

  /// Consulta el nivel actual de batería y estado de carga.
  /// Devuelve [EstadoBateriaDispositivo.desconocido] en plataformas no compatibles o tests.
  static Future<EstadoBateriaDispositivo> obtenerEstadoBateria() async {
    if (kIsWeb) return EstadoBateriaDispositivo.desconocido;
    try {
      final res = await _canal.invokeMapMethod<String, dynamic>(
        'obtenerEstadoBateria',
      );
      if (res == null) return EstadoBateriaDispositivo.desconocido;
      final nivel = (res['porcentaje'] as num?)?.toInt();
      if (nivel == null || nivel < 0 || nivel > 100) {
        return EstadoBateriaDispositivo.desconocido;
      }
      final cargando = res['cargando'] == true;
      return EstadoBateriaDispositivo(porcentaje: nivel, cargando: cargando);
    } catch (_) {
      return EstadoBateriaDispositivo.desconocido;
    }
  }
}
