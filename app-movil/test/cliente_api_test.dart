import 'package:flutter_test/flutter_test.dart';
import 'package:higiene_movil/api/cliente_api.dart';
import 'package:higiene_movil/configuracion.dart';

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
