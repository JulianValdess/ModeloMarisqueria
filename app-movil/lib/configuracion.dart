import 'dart:convert';

import 'package:flutter/services.dart';

/// Configuracion de la app, leida de assets/config.json (no fija en el codigo).
///
/// Para cambiar la direccion del panel se edita ese archivo y se vuelve a compilar.
class Configuracion {
  Configuracion({
    required this.urlApi,
    required this.tiempoEspera,
    this.tiempoEsperaVerificacion = const Duration(seconds: 60),
  });

  static const archivo = 'assets/config.json';

  /// Direccion del panel, p. ej. http://10.0.2.2:5122 (el emulador) o http://192.168.1.50:5122.
  final Uri urlApi;

  /// Cuanto se espera una respuesta antes de decir que el servidor no responde.
  final Duration tiempoEspera;

  /// Verificar tarda mas que una consulta: el panel manda las fotos al servicio de deteccion.
  final Duration tiempoEsperaVerificacion;

  static Future<Configuracion> cargar({AssetBundle? bundle}) async {
    final texto = await (bundle ?? rootBundle).loadString(archivo);
    return desdeJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  static Configuracion desdeJson(Map<String, dynamic> json) {
    final url = Uri.tryParse((json['urlApi'] as String? ?? '').trim());
    if (url == null || !url.hasScheme || url.host.isEmpty) {
      throw const FormatException('En $archivo falta "urlApi" o no es una dirección válida (p. ej. http://10.0.2.2:5122).');
    }
    final segundos = json['segundosEspera'] as int? ?? 10;
    final segundosVerificacion = json['segundosEsperaVerificacion'] as int? ?? 60;
    return Configuracion(
      urlApi: url,
      tiempoEspera: Duration(seconds: segundos),
      tiempoEsperaVerificacion: Duration(seconds: segundosVerificacion),
    );
  }
}
