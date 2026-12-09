import 'dart:convert';

import 'package:higiene_movil/api/cliente_api.dart';
import 'package:higiene_movil/configuracion.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// Respuestas copiadas de la API real del panel (con datos de prueba).

const empleado1001 = {
  'numeroEmpleado': '1001',
  'nombre': 'Ana Lopez Ruiz',
  'puesto': 'Cocinera',
  'activo': true,
  'area': {'id': 1, 'nombre': 'Cocina'},
  'requisitos': ['gorra', 'cubrebocas', 'mandil'],
  'esSupervisor': false,
};

final supervisor3003 = {
  ...empleado1001,
  'numeroEmpleado': '3003',
  'nombre': 'Diego Flores Cruz',
  'esSupervisor': true,
};

const areas = [
  {'id': 2, 'nombre': 'Barra'},
  {'id': 1, 'nombre': 'Cocina'},
];

const resumen1001 = {
  'numeroEmpleado': '1001',
  'nombre': 'Ana Lopez Ruiz',
  'rachaDias': 3,
  'mes': {'verificaciones': 14, 'cumplen': 9, 'porcentaje': 64.3},
  'hoy': {
    'estado': 'noHaCumplido',
    'verificaciones': 1,
    'ultimaVerificacion': '2026-11-29T09:15:00',
    'ultimaCumple': false,
    'faltaronEnLaUltima': ['cubrebocas'],
  },
};

Map<String, dynamic> verificacion(int id, {required bool cumple, List<String> faltaron = const []}) => {
      'id': id,
      'fechaHora': '2026-11-2${id % 10}T08:0$id:00',
      'cumple': cumple,
      'faltaron': faltaron,
      'prendas': [
        for (final p in ['gorra', 'cubrebocas', 'mandil'])
          {'clase': p, 'obligatoria': true, 'detectada': !faltaron.contains(p), 'confianza': 0.8},
      ],
      'umbral': 0.5,
      'versionModelo': 'simulado-0.1',
      'dispositivo': 'Estación cocina',
      'imagenUrl': '/api/verificaciones/$id/imagen',
    };

final pagina1001 = {
  'pagina': 1,
  'tamanoPagina': 20,
  'total': 2,
  'totalPaginas': 1,
  'elementos': [
    verificacion(2, cumple: false, faltaron: ['mandil']),
    verificacion(1, cumple: true),
  ],
};

/// Dos paginas de registros; con resultado=no-cumple, solo el que no cumplio.
Map<String, dynamic> registros(Map<String, String> filtros) {
  Map<String, dynamic> registro(String numero, String nombre, Map<String, dynamic> v) =>
      {'numeroEmpleado': numero, 'nombre': nombre, 'area': 'Cocina', 'verificacion': v};
  final ana = registro('1001', 'Ana Lopez Ruiz', verificacion(2, cumple: false, faltaron: ['mandil']));
  final carlos = registro('1002', 'Carlos Medina Soto', verificacion(1, cumple: true));
  final soloFallas = filtros['resultado'] == 'no-cumple';
  final pagina = int.parse(filtros['pagina']!);
  return {
    'pagina': pagina,
    'tamanoPagina': 20,
    'total': soloFallas ? 1 : 2,
    'totalPaginas': soloFallas ? 1 : 2,
    'elementos': [pagina == 1 ? ana : carlos],
  };
}

Map<String, dynamic> chequeo(String numero, String nombre, String area, {List<String> faltaron = const []}) => {
      'numeroEmpleado': numero,
      'nombre': nombre,
      'area': area,
      'verificaciones': faltaron.isEmpty ? 0 : 1,
      'horaQuePaso': null,
      'ultimaVerificacion': faltaron.isEmpty ? null : '2026-11-29T10:05:00',
      'faltaronEnLaUltima': faltaron,
    };

final turnoActual = {
  'fecha': '2026-11-29',
  'nota': 'No hay turnos en el sistema: se revisan todos los empleados activos.',
  'totales': {'activos': 4, 'pasaron': 1, 'noHanCumplido': 1, 'sinVerificar': 2},
  'pasaron': [chequeo('3001', 'Miguel Torres Rivas', 'Servicio a mesas')],
  'noHanCumplido': [chequeo('2002', 'Sofia Castro Nunez', 'Barra', faltaron: ['gorra'])],
  'sinVerificar': [chequeo('1003', 'Lucia Herrera Vega', 'Cocina'), chequeo('1002', 'Carlos Medina Soto', 'Cocina')],
};

final tableros = {
  'desde': '2026-10-31',
  'hasta': '2026-11-29',
  'area': null,
  'totalVerificaciones': 112,
  'totalIncumplimientos': 58,
  'tarjetas': {
    'dia': '2026-11-29',
    'esHoy': true,
    'verificaciones': 5,
    'cumplen': 3,
    'porcentaje': 60.0,
    'empleadosActivos': 8,
    'sinVerificar': 4,
    'noHanCumplido': 2,
  },
  'porDia': [
    {'etiqueta': '2026-11-27', 'verificaciones': 4, 'cumplen': 1, 'porcentaje': 25.0},
    {'etiqueta': '2026-11-28', 'verificaciones': 0, 'cumplen': 0, 'porcentaje': null},
    {'etiqueta': '2026-11-29', 'verificaciones': 5, 'cumplen': 3, 'porcentaje': 60.0},
  ],
  'porArea': [
    {'etiqueta': 'Barra', 'verificaciones': 28, 'cumplen': 10, 'porcentaje': 35.7},
    {'etiqueta': 'Cocina', 'verificaciones': 42, 'cumplen': 19, 'porcentaje': 45.2},
  ],
  'porHora': [
    {'etiqueta': '08', 'verificaciones': 7, 'cumplen': 5, 'porcentaje': 71.4},
    {'etiqueta': '20', 'verificaciones': 8, 'cumplen': 1, 'porcentaje': 12.5},
  ],
  'faltas': [
    {'clase': 'cubrebocas', 'veces': 30, 'porcentajeDeIncumplimientos': 51.7},
    {'clase': 'gorra', 'veces': 20, 'porcentajeDeIncumplimientos': 34.5},
    {'clase': 'mandil', 'veces': 10, 'porcentajeDeIncumplimientos': 17.2},
  ],
  'empleados': [
    {'numeroEmpleado': '1002', 'nombre': 'Carlos Medina Soto', 'area': 'Cocina', 'verificaciones': 14, 'cumplen': 2, 'porcentaje': 14.3, 'diasConIncidencia': ['2026-11-02', '2026-11-08']},
  ],
};

const resultadoVerificacion = {
  'id': 200,
  'cumple': false,
  'empleado': empleado1001,
  'faltan': ['cubrebocas'],
  'faltanTexto': 'cubrebocas',
  'mensajeVoz': 'Ana Lopez Ruiz, falta cubrebocas',
  'prendas': [
    {'clase': 'gorra', 'obligatoria': true, 'detectada': true, 'confianza': 0.9},
    {'clase': 'cubrebocas', 'obligatoria': true, 'detectada': false, 'confianza': 0.1},
    {'clase': 'mandil', 'obligatoria': true, 'detectada': true, 'confianza': 0.8},
  ],
  'umbral': 0.5,
  'versionModelo': 'simulado-0.1',
  'cuadrosEvaluados': 5,
  'fechaHora': '2026-11-29T12:00:00',
  'imagenUrl': '/api/verificaciones/200/imagen',
};

final configPrueba = Configuracion(
  urlApi: Uri.parse('http://servidor-de-prueba:5122'),
  tiempoEspera: const Duration(milliseconds: 200),
  tiempoEsperaVerificacion: const Duration(milliseconds: 200),
);

/// La ultima solicitud que recibio la API falsa (para revisar que mando la app).
http.BaseRequest? ultimaSolicitud;

http.Response _json(Object cuerpo, [int codigo = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(cuerpo)), codigo, headers: {'content-type': 'application/json'});

http.Response _problema(int codigo, String detalle) => _json({'status': codigo, 'detail': detalle}, codigo);

/// Una API falsa que responde como el panel.
ClienteApi apiFalsa({bool caida = false, bool lenta = false, bool deteccionCaida = false}) {
  return ClienteApi(configPrueba, cliente: MockClient((solicitud) async {
    ultimaSolicitud = solicitud;
    if (caida) throw http.ClientException('Connection refused', solicitud.url);
    if (lenta) await Future<void>.delayed(const Duration(seconds: 1));

    final ruta = solicitud.url.path;
    if (solicitud.method == 'POST' && ruta == '/api/verificaciones') {
      return deteccionCaida
          ? _problema(503, 'No se pudo revisar el equipo en este momento. No se guardó ningún registro.')
          : _json(resultadoVerificacion, 201);
    }
    if (ruta == '/api/supervision/turno-actual') return _json(turnoActual);
    if (ruta == '/api/tableros/resumen') return _json(tableros);
    if (ruta == '/api/areas') return _json(areas);
    if (ruta == '/api/verificaciones') return _json(registros(solicitud.url.queryParameters));
    if (ruta == '/api/empleados/1001/resumen') return _json(resumen1001);
    if (ruta == '/api/empleados/1001/verificaciones') return _json(pagina1001);

    final numero = solicitud.url.pathSegments.last;
    return switch (numero) {
      '1001' => _json(empleado1001),
      '3003' => _json(supervisor3003),
      '2002' => _json({...empleado1001, 'numeroEmpleado': '2002', 'nombre': 'Dado De Baja', 'activo': false}),
      '5000' => http.Response('{"title":"Error","status":500}', 500),
      _ => _problema(404, 'No existe el número de empleado $numero.'),
    };
  }));
}
