import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:higiene_movil/api/cliente_api.dart';
import 'package:higiene_movil/configuracion.dart';
import 'package:http/http.dart' as http;

import 'apoyo.dart';

void main() {
  test('empleado que existe', () async {
    final e = await apiFalsa().obtenerEmpleado('1001');
    expect(e.nombre, 'Ana Lopez Ruiz');
    expect(e.areaNombre, 'Cocina');
    expect(e.requisitos, ['gorra', 'cubrebocas', 'mandil']);
    expect(e.activo, isTrue);
  });

  test('numero que no existe: 404 con mensaje claro', () async {
    await expectLater(
      apiFalsa().obtenerEmpleado('9999'),
      throwsA(isA<ErrorApi>()
          .having((e) => e.tipo, 'tipo', TipoErrorApi.noEncontrado)
          .having((e) => e.mensaje, 'mensaje', contains('9999'))),
    );
  });

  test('la API no responde (conexion rechazada)', () async {
    await expectLater(
      apiFalsa(caida: true).obtenerEmpleado('1001'),
      throwsA(isA<ErrorApi>()
          .having((e) => e.tipo, 'tipo', TipoErrorApi.sinConexion)
          .having((e) => e.mensaje, 'mensaje', contains('servidor-de-prueba'))),
    );
  });

  test('la API tarda demasiado', () async {
    await expectLater(
      apiFalsa(lenta: true).obtenerEmpleado('1001'),
      throwsA(isA<ErrorApi>()
          .having((e) => e.tipo, 'tipo', TipoErrorApi.sinConexion)
          .having((e) => e.mensaje, 'mensaje', contains('no respondió a tiempo'))),
    );
  });

  test('error del servidor (500)', () async {
    await expectLater(
      apiFalsa().obtenerEmpleado('5000'),
      throwsA(isA<ErrorApi>().having((e) => e.tipo, 'tipo', TipoErrorApi.servidor)),
    );
  });

  test('resumen e historial', () async {
    final api = apiFalsa();
    final resumen = await api.obtenerResumen('1001');
    expect(resumen.rachaDias, 3);
    expect(resumen.mesPorcentaje, 64.3);
    expect(resumen.hoyFaltaronEnLaUltima, ['cubrebocas']);

    final pagina = await api.obtenerVerificaciones('1001');
    expect(pagina.elementos, hasLength(2));
    expect(pagina.elementos.first.faltaron, ['mandil']);
    expect(pagina.hayMas, isFalse);
    expect(api.urlImagen(pagina.elementos.first.imagenUrl).toString(),
        'http://servidor-de-prueba:5122/api/verificaciones/2/imagen');
  });

  test('tableros manda las fechas como yyyy-MM-dd', () async {
    final api = apiFalsa();
    final t = await api.obtenerTableros(desde: DateTime(2026, 11, 3), hasta: DateTime(2026, 11, 29));
    expect(ultimaSolicitud!.url.query, 'desde=2026-11-03&hasta=2026-11-29');
    expect(t.porcentajeTotal!.round(), 48);
    expect(t.faltas.first.clase, 'cubrebocas');
  });

  test('verificar manda el numero, el dispositivo y las 5 imagenes en multipart', () async {
    final api = apiFalsa();
    final r = await api.verificar(
      numeroEmpleado: '1001',
      dispositivo: 'App móvil · revisó 3001',
      imagenes: List.generate(5, (i) => Uint8List.fromList([0xFF, 0xD8, i])),
    );
    expect(r.cumple, isFalse);
    expect(r.mensajeVoz, 'Ana Lopez Ruiz, falta cubrebocas');

    // MockClient recibe el formulario ya armado: se revisa el cuerpo que viajaria por la red.
    final enviada = ultimaSolicitud as http.Request;
    expect(enviada.headers['content-type'], startsWith('multipart/form-data'));
    final cuerpo = utf8.decode(enviada.bodyBytes, allowMalformed: true);
    expect(cuerpo, contains('name="numeroEmpleado"\r\n\r\n1001'));
    // Con acentos, esa parte lleva cabeceras extra (charset=utf-8) antes del valor.
    expect(cuerpo, contains('name="dispositivo"'));
    expect(cuerpo, contains('\r\n\r\nApp móvil · revisó 3001\r\n'));
    expect('name="imagenes"'.allMatches(cuerpo), hasLength(5));
  });

  test('verificar con el servicio de deteccion caido: error con el mensaje del panel', () async {
    await expectLater(
      apiFalsa(deteccionCaida: true).verificar(numeroEmpleado: '1001', dispositivo: 'x', imagenes: [Uint8List(1)]),
      throwsA(isA<ErrorApi>()
          .having((e) => e.tipo, 'tipo', TipoErrorApi.servidor)
          .having((e) => e.mensaje, 'mensaje', contains('No se guardó ningún registro'))),
    );
  });

  group('configuracion', () {
    test('lee la URL y el tiempo de espera', () {
      final c = Configuracion.desdeJson({'urlApi': 'http://192.168.1.50:5122', 'segundosEspera': 5});
      expect(c.urlApi.host, '192.168.1.50');
      expect(c.tiempoEspera, const Duration(seconds: 5));
    });

    test('URL vacia o invalida: error que dice que corregir', () {
      expect(() => Configuracion.desdeJson({'urlApi': ''}), throwsA(isA<FormatException>()));
      expect(() => Configuracion.desdeJson({'urlApi': 'no es url'}), throwsA(isA<FormatException>()));
    });
  });
}
