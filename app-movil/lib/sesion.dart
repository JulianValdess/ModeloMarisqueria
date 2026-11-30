import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api/cliente_api.dart';
import 'modelos/empleado.dart';

/// Quien esta usando la app. Se identifica solo con su numero de empleado (sin contrasena) y se
/// recuerda en el telefono para no teclearlo cada vez, hasta que cierre sesion.
class Sesion extends ChangeNotifier {
  Sesion(this.api);

  static const _claveEmpleado = 'sesion.empleado';

  final ClienteApi api;

  Empleado? _empleado;
  Empleado? get empleado => _empleado;
  bool get iniciada => _empleado != null;

  /// Un aviso para la pantalla de acceso (p. ej. si el numero se dio de baja).
  String? avisoAlSalir;

  /// Al abrir la app: si ya habia sesion, entra directo con lo guardado (aunque no haya red) y
  /// despues revisa en segundo plano que el numero siga activo.
  Future<void> restaurar() async {
    final preferencias = await SharedPreferences.getInstance();
    final guardado = preferencias.getString(_claveEmpleado);
    if (guardado == null) return;
    try {
      _empleado = Empleado.fromJson(jsonDecode(guardado) as Map<String, dynamic>);
    } catch (_) {
      await preferencias.remove(_claveEmpleado); // dato viejo o danado: se pide el numero de nuevo
    }
    notifyListeners();
  }

  /// Revisa con la API que el empleado siga existiendo y activo, y actualiza sus datos
  /// (p. ej. si le cambiaron de area). Sin red no pasa nada: se queda con lo guardado.
  Future<void> actualizar() async {
    final actual = _empleado;
    if (actual == null) return;
    try {
      final nuevo = await api.obtenerEmpleado(actual.numeroEmpleado);
      if (!nuevo.activo) {
        await cerrarSesion(aviso: 'Su número ${nuevo.numeroEmpleado} está dado de baja. Avise al encargado.');
        return;
      }
      await _guardar(nuevo);
    } on ErrorApi catch (e) {
      if (e.tipo == TipoErrorApi.noEncontrado) {
        await cerrarSesion(aviso: 'Su número ${actual.numeroEmpleado} ya no está registrado.');
      }
    }
  }

  /// Valida el numero con la API y, si existe y esta activo, inicia sesion.
  /// Lanza ErrorApi con un mensaje listo para mostrarse si algo falla.
  Future<void> entrar(String numero) async {
    numero = numero.trim();
    if (!RegExp(r'^\d{1,10}$').hasMatch(numero)) {
      throw ErrorApi(TipoErrorApi.solicitud, 'Escriba su número de empleado (solo dígitos).');
    }
    final empleado = await api.obtenerEmpleado(numero);
    if (!empleado.activo) {
      throw ErrorApi(TipoErrorApi.solicitud, 'El número $numero está dado de baja. Avise al encargado.');
    }
    avisoAlSalir = null;
    await _guardar(empleado);
  }

  Future<void> cerrarSesion({String? aviso}) async {
    final preferencias = await SharedPreferences.getInstance();
    await preferencias.remove(_claveEmpleado);
    _empleado = null;
    avisoAlSalir = aviso;
    notifyListeners();
  }

  Future<void> _guardar(Empleado empleado) async {
    final preferencias = await SharedPreferences.getInstance();
    await preferencias.setString(_claveEmpleado, jsonEncode(empleado.toJson()));
    _empleado = empleado;
    notifyListeners();
  }
}
