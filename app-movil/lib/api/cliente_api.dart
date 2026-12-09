import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../configuracion.dart';
import '../modelos/empleado.dart';
import '../modelos/historial.dart';
import '../modelos/supervision.dart';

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
    final json = await _getJson('/api/empleados/${Uri.encodeComponent(numeroEmpleado)}',
        noEncontrado: 'No existe el número de empleado $numeroEmpleado. Revíselo.');
    return Empleado.fromJson(json);
  }

  /// GET /api/empleados/{numeroEmpleado}/resumen: racha, mes y hoy.
  Future<ResumenEmpleado> obtenerResumen(String numeroEmpleado) async =>
      ResumenEmpleado.fromJson(await _getJson('/api/empleados/${Uri.encodeComponent(numeroEmpleado)}/resumen'));

  /// GET /api/empleados/{numeroEmpleado}/verificaciones, lo mas reciente primero.
  Future<PaginaVerificaciones> obtenerVerificaciones(String numeroEmpleado, {int pagina = 1, int tamano = 20}) async =>
      PaginaVerificaciones.fromJson(await _getJson(
          '/api/empleados/${Uri.encodeComponent(numeroEmpleado)}/verificaciones?pagina=$pagina&tamanoPagina=$tamano'));

  /// GET /api/supervision/turno-actual
  Future<TurnoActual> obtenerTurnoActual() async =>
      TurnoActual.fromJson(await _getJson('/api/supervision/turno-actual'));

  /// GET /api/areas, para los filtros.
  Future<List<Area>> obtenerAreas() async {
    final lista = await _getJson<List<dynamic>>('/api/areas');
    return lista.map((a) => Area.fromJson(a as Map<String, dynamic>)).toList();
  }

  /// GET /api/verificaciones: registros de TODOS los empleados, lo mas reciente primero.
  /// [empleado] es el numero (empieza con) o parte del nombre; [cumple] null = todos.
  Future<PaginaRegistros> obtenerRegistros({
    DateTime? desde,
    String empleado = '',
    int? areaId,
    bool? cumple,
    int pagina = 1,
    int tamano = 20,
  }) async {
    final filtros = [
      if (desde != null) 'desde=${_iso(desde)}',
      if (empleado.trim().isNotEmpty) 'empleado=${Uri.encodeQueryComponent(empleado.trim())}',
      if (areaId != null) 'areaId=$areaId',
      if (cumple != null) 'resultado=${cumple ? 'cumple' : 'no-cumple'}',
      'pagina=$pagina',
      'tamanoPagina=$tamano',
    ];
    return PaginaRegistros.fromJson(await _getJson('/api/verificaciones?${filtros.join('&')}'));
  }

  /// GET /api/tableros/resumen. Sin fechas: los ultimos 30 dias.
  Future<Tableros> obtenerTableros({DateTime? desde, DateTime? hasta, int? areaId}) async {
    final filtros = [
      if (desde != null) 'desde=${_iso(desde)}',
      if (hasta != null) 'hasta=${_iso(hasta)}',
      if (areaId != null) 'areaId=$areaId',
    ];
    return Tableros.fromJson(await _getJson('/api/tableros/resumen${filtros.isEmpty ? '' : '?${filtros.join('&')}'}'));
  }

  /// POST /api/verificaciones: manda la rafaga de fotos. El panel llama al servicio de deteccion,
  /// cruza con lo que exige el area y guarda. Si el servicio esta caido responde 503 y no guarda nada.
  Future<ResultadoVerificacion> verificar({
    required String numeroEmpleado,
    required String dispositivo,
    required List<Uint8List> imagenes,
  }) async {
    final solicitud = http.MultipartRequest('POST', config.urlApi.resolve('/api/verificaciones'))
      ..headers['Accept'] = 'application/json'
      ..fields['numeroEmpleado'] = numeroEmpleado
      ..fields['dispositivo'] = dispositivo;
    for (var i = 0; i < imagenes.length; i++) {
      solicitud.files.add(http.MultipartFile.fromBytes('imagenes', imagenes[i], filename: 'cuadro${i + 1}.jpg'));
    }

    final respuesta = await _enviar(
      () async => http.Response.fromStream(await _http.send(solicitud)),
      config.tiempoEsperaVerificacion,
    );
    return ResultadoVerificacion.fromJson(_json(respuesta,
        noEncontrado: 'No existe el número de empleado $numeroEmpleado. Revíselo.'));
  }

  /// La direccion completa de una imagen anotada (la API la da relativa).
  Uri urlImagen(String relativa) => config.urlApi.resolve(relativa);

  /// T es la forma del JSON que se espera: un objeto (Map) o una lista.
  Future<T> _getJson<T>(String ruta, {String? noEncontrado}) async {
    final url = config.urlApi.resolve(ruta);
    final respuesta = await _enviar(
      () => _http.get(url, headers: {'Accept': 'application/json'}),
      config.tiempoEspera,
    );
    return _json(respuesta, noEncontrado: noEncontrado);
  }

  /// Hace la llamada y convierte cualquier falla de red en un ErrorApi con mensaje claro.
  Future<http.Response> _enviar(Future<http.Response> Function() llamada, Duration espera) async {
    try {
      return await llamada().timeout(espera);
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
  T _json<T>(http.Response respuesta, {String? noEncontrado}) {
    final codigo = respuesta.statusCode;
    Object? cuerpo;
    try {
      cuerpo = jsonDecode(utf8.decode(respuesta.bodyBytes));
    } catch (_) {
      cuerpo = null;
    }

    if (codigo >= 200 && codigo < 300) {
      if (cuerpo is! T || cuerpo == null) {
        throw ErrorApi(TipoErrorApi.servidor, 'El servidor respondió algo que la app no entiende.');
      }
      return cuerpo as T;
    }

    // Los errores de la API vienen como ProblemDetails, con el mensaje en "detail".
    final detalle = cuerpo is Map<String, dynamic> ? cuerpo['detail'] as String? : null;
    if (codigo == 404) {
      throw ErrorApi(TipoErrorApi.noEncontrado, noEncontrado ?? detalle ?? 'No se encontró lo que se buscaba.');
    }
    if (codigo >= 500) {
      throw ErrorApi(TipoErrorApi.servidor, detalle ?? 'El servidor tuvo un problema ($codigo). Intente más tarde.');
    }
    throw ErrorApi(TipoErrorApi.solicitud, detalle ?? 'La solicitud no es válida ($codigo).');
  }

  static String _iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
