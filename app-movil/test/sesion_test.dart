import 'package:flutter_test/flutter_test.dart';
import 'package:higiene_movil/api/cliente_api.dart';
import 'package:higiene_movil/sesion.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoyo.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('entrar guarda el numero y al volver a abrir la app ya no lo pide', () async {
    final sesion = Sesion(apiFalsa());
    await sesion.entrar(' 1001 ');
    expect(sesion.iniciada, isTrue);

    // "Volver a abrir la app": una sesion nueva que lee lo guardado, aunque la API este caida.
    final otraVez = Sesion(apiFalsa(caida: true));
    await otraVez.restaurar();
    expect(otraVez.empleado?.nombre, 'Ana Lopez Ruiz');
  });

  test('cerrar sesion borra lo guardado', () async {
    final sesion = Sesion(apiFalsa());
    await sesion.entrar('1001');
    await sesion.cerrarSesion();
    expect(sesion.iniciada, isFalse);

    final otraVez = Sesion(apiFalsa());
    await otraVez.restaurar();
    expect(otraVez.iniciada, isFalse);
  });

  test('un empleado dado de baja no entra', () async {
    final sesion = Sesion(apiFalsa());
    await expectLater(sesion.entrar('2002'),
        throwsA(isA<ErrorApi>().having((e) => e.mensaje, 'mensaje', contains('dado de baja'))));
    expect(sesion.iniciada, isFalse);
  });

  test('numero con letras o vacio: no llama a la API', () async {
    final sesion = Sesion(apiFalsa(caida: true)); // si llamara a la API, el error seria otro
    for (final numero in ['', '12a', '12345678901']) {
      await expectLater(sesion.entrar(numero),
          throwsA(isA<ErrorApi>().having((e) => e.tipo, 'tipo', TipoErrorApi.solicitud)));
    }
  });

  test('actualizar: si lo dieron de baja, cierra la sesion con aviso', () async {
    final sesion = Sesion(apiFalsa());
    await sesion.entrar('1001');

    SharedPreferences.setMockInitialValues({
      'sesion.empleado': '{"numeroEmpleado":"2002","nombre":"X","puesto":"Y","activo":true,'
          '"area":{"id":2,"nombre":"Barra"},"requisitos":["gorra"]}',
    });
    final guardada = Sesion(apiFalsa());
    await guardada.restaurar();
    await guardada.actualizar();
    expect(guardada.iniciada, isFalse);
    expect(guardada.avisoAlSalir, contains('dado de baja'));
  });

  test('actualizar sin red: se queda con lo guardado', () async {
    final sesion = Sesion(apiFalsa());
    await sesion.entrar('1001');
    final sinRed = Sesion(apiFalsa(caida: true));
    await sinRed.restaurar();
    await sinRed.actualizar();
    expect(sinRed.iniciada, isTrue);
  });
}
