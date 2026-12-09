/// Un empleado, tal como lo devuelve GET /api/empleados/{numeroEmpleado}.
class Empleado {
  Empleado({
    required this.numeroEmpleado,
    required this.nombre,
    required this.puesto,
    required this.activo,
    required this.areaId,
    required this.areaNombre,
    required this.requisitos,
    this.esSupervisor = false,
  });

  final String numeroEmpleado;
  final String nombre;
  final String puesto;

  /// Falso si esta dado de baja: no puede usar la app.
  final bool activo;
  final int areaId;
  final String areaNombre;

  /// Prendas que exige su area, en orden: gorra, cubrebocas, mandil.
  final List<String> requisitos;

  /// Ve los registros y estadisticas de todos, y puede verificar a otros. Se marca en el panel (Empleados).
  final bool esSupervisor;

  factory Empleado.fromJson(Map<String, dynamic> json) {
    final area = json['area'] as Map<String, dynamic>;
    return Empleado(
      numeroEmpleado: json['numeroEmpleado'] as String,
      nombre: json['nombre'] as String,
      puesto: json['puesto'] as String,
      activo: json['activo'] as bool,
      areaId: area['id'] as int,
      areaNombre: area['nombre'] as String,
      requisitos: (json['requisitos'] as List<dynamic>).cast<String>(),
      // Una sesion guardada por una version anterior de la app no trae este dato.
      esSupervisor: json['esSupervisor'] as bool? ?? false,
    );
  }

  /// La misma forma que la API, para guardarlo en el telefono.
  Map<String, dynamic> toJson() => {
        'numeroEmpleado': numeroEmpleado,
        'nombre': nombre,
        'puesto': puesto,
        'activo': activo,
        'area': {'id': areaId, 'nombre': areaNombre},
        'requisitos': requisitos,
        'esSupervisor': esSupervisor,
      };
}
