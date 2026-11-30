import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../configuracion.dart';
import '../modelos/empleado.dart';

/// Que tipo de problema hubo al hablar con la API. La pantalla decide que mostrar segun esto.
enum TipoErrorApi {
  /// No se pudo conectar o el servidor no respondio a tiempo.
  sinConexion,

  /// Lo que se busco no existe (404).
  noEncontrado,

  /// El servidor contesto con un error (5xx) o con algo que no se entiende.
  servidor,

  /// La solicitud tenia un dato no valido (400, 409...).
  solicitud,
}

/// Un error al hablar con la API, con un mensaje listo para mostrarse.
class ErrorApi implements Exception {
  ErrorApi(this.tipo, this.mensaje);

  final TipoErrorApi tipo;
  final String mensaje;

  @override
  String toString() => mensaje;
}

/// Cliente de la API del panel. La app NUNCA habla con el servicio de Python: todo pasa por aqui.
class ClienteApi {
  ClienteApi(this.config, {http.Client? cliente}) : _http = cliente ?? http.Client();

  final Configuracion config;
  final http.Client _http;

  /// GET /api/empleados/{numeroEmpleado}
  Future<Empleado> obtenerEmpleado(String numeroEmpleado) async {
    final respuesta = await _get('/api/empleados/${Uri.encodeComponent(numeroEmpleado)}');
    if (respuesta.statusCode == 404) {
      throw ErrorApi(TipoErrorApi.noEncontrado, 'No existe el número de empleado $numeroEmpleado. Revíselo.');
    }
    return Empleado.fromJson(_json(respuesta));
  }

  /// Hace un GET y convierte cualquier falla de red en un ErrorApi con mensaje claro.
  Future<http.Response> _get(String ruta) async {
    final url = config.urlApi.resolve(ruta);
    try {
      return await _http.get(url, headers: {'Accept': 'application/json'}).timeout(config.tiempoEspera);
    } on TimeoutException {
      throw ErrorApi(TipoErrorApi.sinConexion,
          'El servidor no respondió a tiempo. Revise su conexión e intente de nuevo.');
    } on SocketException {
      throw _sinConexion();
    } on http.ClientException {
      throw _sinConexion();
    }
  }

  ErrorApi _sinConexion() => ErrorApi(
        TipoErrorApi.sinConexion,
        'No se pudo conectar con el servidor (${config.urlApi}). Revise que el panel esté encendido '
        'y que el teléfono esté en la misma red.',
      );

  /// Lee el JSON de una respuesta correcta; si es un error, lanza ErrorApi con el mensaje del servidor.
  Map<String, dynamic> _json(http.Response respuesta) {
    final codigo = respuesta.statusCode;
    Map<String, dynamic>? cuerpo;
    try {
      cuerpo = jsonDecode(utf8.decode(respuesta.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      cuerpo = null;
    }

    if (codigo >= 200 && codigo < 300) {
      if (cuerpo == null) {
        throw ErrorApi(TipoErrorApi.servidor, 'El servidor respondió algo que la app no entiende.');
      }
      return cuerpo;
    }

    // Los errores de la API vienen como ProblemDetails, con el mensaje en "detail".
    final detalle = cuerpo?['detail'] as String?;
    if (codigo >= 500) {
      throw ErrorApi(TipoErrorApi.servidor, detalle ?? 'El servidor tuvo un problema ($codigo). Intente más tarde.');
    }
    throw ErrorApi(TipoErrorApi.solicitud, detalle ?? 'La solicitud no es válida ($codigo).');
  }
}
