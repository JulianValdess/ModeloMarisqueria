import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'modelos/historial.dart';

/// Dice el resultado en voz alta. Si el telefono tiene instalada una voz en espanol se usa esa, porque
/// puede decir el nombre. Si no, suena una grabacion que ya viene en la app (assets/voz), sin el nombre:
/// asi siempre hay voz, sin instalar nada y sin internet.
class Voz {
  Voz() {
    _tts.setErrorHandler((_) => _reproducirPendiente());
  }

  static const canal = MethodChannel('higiene/voz');
  static const _orden = ['gorra', 'cubrebocas', 'mandil'];

  final _tts = FlutterTts();

  /// Grabacion que suena si la voz del telefono falla a medio camino.
  String? _pendiente;

  /// Cambia con cada frase y al callar: lo que se quedo esperando de una frase anterior ya no suena.
  int _turno = 0;

  /// Nombre del archivo (sin extension) que dice este resultado.
  static String grabacion(ResultadoVerificacion r) =>
      r.cumple ? 'completo' : ['falta', ..._orden.where(r.faltan.contains)].join('_');

  Future<void> decirResultado(ResultadoVerificacion r) => _decir(r.mensajeVoz, grabacion(r));

  Future<void> decirError() => _decir('No se pudo verificar.', 'error');

  Future<void> callar() async {
    _turno++;
    _pendiente = null;
    try {
      await canal.invokeMethod<void>('detener');
      await _tts.stop();
    } catch (_) {
      // No habia nada sonando.
    }
  }

  Future<void> _decir(String texto, String grabacion) async {
    await callar();
    final turno = _turno;
    _pendiente = grabacion;
    try {
      final idioma = await _idiomaInstalado().timeout(const Duration(seconds: 2));
      if (turno != _turno) return;
      if (idioma != null) {
        await _tts.setLanguage(idioma);
        await _tts.setSpeechRate(0.5);
        if (turno != _turno) return;
        if (await _tts.speak(texto) == 1) return;
      }
    } catch (_) {
      // Sin motor de voz, o no respondio: suena la grabacion.
    }
    if (turno == _turno) await _reproducirPendiente();
  }

  /// es-MX si esta instalada; si no, cualquier espanol instalado. Las que solo aparecen en la lista pero
  /// faltan por descargar no cuentan: se quedarian calladas.
  Future<String?> _idiomaInstalado() async {
    final idiomas = ((await _tts.getLanguages) as List<dynamic>? ?? []).cast<String>();
    final espanol = idiomas.where((i) => i.toLowerCase().startsWith('es')).toSet();
    for (final idioma in {if (espanol.contains('es-MX')) 'es-MX', ...espanol}) {
      if (await _tts.isLanguageInstalled(idioma) == true) return idioma;
    }
    return null;
  }

  Future<void> _reproducirPendiente() async {
    final grabacion = _pendiente;
    _pendiente = null;
    if (grabacion == null) return;
    try {
      await canal.invokeMethod<void>('reproducir', 'assets/voz/$grabacion.wav');
    } catch (_) {
      // Sin voz el resultado sigue en pantalla: no es motivo para fallar.
    }
  }
}
