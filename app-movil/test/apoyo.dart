import 'dart:convert';

import 'package:higiene_movil/api/cliente_api.dart';
import 'package:higiene_movil/configuracion.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Lo que devuelve la API para el empleado 1001 (copiado de una respuesta real).
const empleado1001 = {
  'numeroEmpleado': '1001',
  'nombre': 'Ana Lopez Ruiz',
  'puesto': 'Cocinera',
  'activo': true,
  'area': {'id': 1, 'nombre': 'Cocina'},
  'requisitos': ['gorra', 'cubrebocas', 'mandil'],
};

final configPrueba = Configuracion(
  urlApi: Uri.parse('http://servidor-de-prueba:5122'),
  tiempoEspera: const Duration(milliseconds: 200),
);

/// Una API falsa: responde segun el numero de empleado de la ruta.
ClienteApi apiFalsa({bool caida = false, bool lenta = false}) {
  return ClienteApi(configPrueba, cliente: MockClient((solicitud) async {
    if (caida) throw http.ClientException('Connection refused', solicitud.url);
    if (lenta) await Future<void>.delayed(const Duration(seconds: 1));

    final numero = solicitud.url.pathSegments.last;
    final json = switch (numero) {
      '1001' => empleado1001,
      '2002' => {...empleado1001, 'numeroEmpleado': '2002', 'nombre': 'Dado De Baja', 'activo': false},
      '5000' => null, // provoca un 500
      _ => null,
    };
    if (numero == '5000') {
      return http.Response('{"title":"Error","status":500}', 500);
    }
    if (json == null) {
      return http.Response(
          jsonEncode({'status': 404, 'detail': 'No existe el número de empleado $numero.'}), 404,
          headers: {'content-type': 'application/problem+json'});
    }
    return http.Response.bytes(utf8.encode(jsonEncode(json)), 200, headers: {'content-type': 'application/json'});
  }));
}
