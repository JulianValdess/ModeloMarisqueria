import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:higiene_movil/modelos/historial.dart';
import 'package:higiene_movil/voz.dart';

import 'apoyo.dart';

ResultadoVerificacion _resultado(List<String> faltan) =>
    ResultadoVerificacion.fromJson({...resultadoVerificacion, 'cumple': faltan.isEmpty, 'faltan': faltan});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final mensajero = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const tts = MethodChannel('flutter_tts');

  late List<String> dicho;
  late List<String> grabaciones;

  /// Telefono de mentira: que idiomas lista, cuales tiene instalados y si logra hablar.
  void telefono({List<String> idiomas = const [], List<String> instalados = const [], int habla = 1}) {
    dicho = [];
    grabaciones = [];
    mensajero.setMockMethodCallHandler(tts, (llamada) async {
      switch (llamada.method) {
        case 'getLanguages':
          return idiomas;
        case 'isLanguageInstalled':
          return instalados.contains(llamada.arguments);
        case 'speak':
          // En Android el plugin manda un mapa; en la PC donde corren las pruebas, solo el texto.
          final a = llamada.arguments;
          if (habla == 1) dicho.add((a is Map ? a['text'] : a) as String);
          return habla;
      }
      return 1;
    });
    mensajero.setMockMethodCallHandler(Voz.canal, (llamada) async {
      if (llamada.method == 'reproducir') grabaciones.add(llamada.arguments as String);
      return null;
    });
  }

  test('cada resultado posible tiene su grabacion en la app', () {
    const prendas = ['gorra', 'cubrebocas', 'mandil'];
    final nombres = {'error'};
    for (var i = 0; i < 8; i++) {
      // Al reves, para comprobar que el orden en que llegan no importa.
      final faltan = [for (var p = 2; p >= 0; p--) if (i & (1 << p) != 0) prendas[p]];
      nombres.add(Voz.grabacion(_resultado(faltan)));
    }
    expect(nombres, hasLength(9));
    for (final n in nombres) {
      expect(File('assets/voz/$n.wav').existsSync(), isTrue, reason: n);
    }
  });

  test('con voz en espanol instalada, la usa y dice el nombre', () async {
    telefono(idiomas: ['en-US', 'es-ES', 'es-MX'], instalados: ['es-ES', 'es-MX']);
    await Voz().decirResultado(_resultado(['cubrebocas']));
    expect(dicho, ['Ana Lopez Ruiz, falta cubrebocas']);
    expect(grabaciones, isEmpty);
  });

  test('sin voz en espanol, o sin descargar, suena la grabacion', () async {
    for (final idiomas in [<String>[], ['en-US'], ['es-MX']]) {
      telefono(idiomas: idiomas);
      await Voz().decirResultado(_resultado(['cubrebocas']));
      expect(dicho, isEmpty);
      expect(grabaciones, ['assets/voz/falta_cubrebocas.wav']);
    }
  });

  test('si la voz del telefono falla, suena la grabacion', () async {
    telefono(idiomas: ['es-MX'], instalados: ['es-MX'], habla: 0);
    await Voz().decirError();
    expect(grabaciones, ['assets/voz/error.wav']);
  });
}
