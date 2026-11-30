// Respuestas de la API para "Supervision".

/// Un empleado en la lista del turno (GET /api/supervision/turno-actual).
class Chequeo {
  Chequeo({
    required this.numeroEmpleado,
    required this.nombre,
    required this.area,
    required this.verificaciones,
    this.horaQuePaso,
    this.ultimaVerificacion,
    required this.faltaronEnLaUltima,
  });

  final String numeroEmpleado;
  final String nombre;
  final String area;
  final int verificaciones;
  final DateTime? horaQuePaso;
  final DateTime? ultimaVerificacion;
  final List<String> faltaronEnLaUltima;

  factory Chequeo.fromJson(Map<String, dynamic> j) => Chequeo(
        numeroEmpleado: j['numeroEmpleado'] as String,
        nombre: j['nombre'] as String,
        area: j['area'] as String,
        verificaciones: j['verificaciones'] as int,
        horaQuePaso: _fecha(j['horaQuePaso']),
        ultimaVerificacion: _fecha(j['ultimaVerificacion']),
        faltaronEnLaUltima: (j['faltaronEnLaUltima'] as List<dynamic>).cast<String>(),
      );
}

class TurnoActual {
  TurnoActual({required this.pasaron, required this.noHanCumplido, required this.sinVerificar, required this.nota});

  final List<Chequeo> pasaron;
  final List<Chequeo> noHanCumplido;
  final List<Chequeo> sinVerificar;
  final String nota;

  int get activos => pasaron.length + noHanCumplido.length + sinVerificar.length;

  factory TurnoActual.fromJson(Map<String, dynamic> j) {
    List<Chequeo> lista(String clave) =>
        (j[clave] as List<dynamic>).map((c) => Chequeo.fromJson(c as Map<String, dynamic>)).toList();
    return TurnoActual(
      pasaron: lista('pasaron'),
      noHanCumplido: lista('noHanCumplido'),
      sinVerificar: lista('sinVerificar'),
      nota: j['nota'] as String,
    );
  }
}

/// Un porcentaje de cumplimiento con su base (por dia, area u hora).
class Porcentaje {
  Porcentaje({required this.etiqueta, required this.verificaciones, required this.cumplen, this.porcentaje});

  final String etiqueta;
  final int verificaciones;
  final int cumplen;
  final double? porcentaje;

  factory Porcentaje.fromJson(Map<String, dynamic> j) => Porcentaje(
        etiqueta: j['etiqueta'] as String,
        verificaciones: j['verificaciones'] as int,
        cumplen: j['cumplen'] as int,
        porcentaje: (j['porcentaje'] as num?)?.toDouble(),
      );
}

class Falta {
  Falta({required this.clase, required this.veces, required this.porcentajeDeIncumplimientos});

  final String clase;
  final int veces;
  final double porcentajeDeIncumplimientos;

  factory Falta.fromJson(Map<String, dynamic> j) => Falta(
        clase: j['clase'] as String,
        veces: j['veces'] as int,
        porcentajeDeIncumplimientos: (j['porcentajeDeIncumplimientos'] as num).toDouble(),
      );
}

class EmpleadoTablero {
  EmpleadoTablero({required this.nombre, required this.area, required this.verificaciones, this.porcentaje, required this.diasConIncidencia});

  final String nombre;
  final String area;
  final int verificaciones;
  final double? porcentaje;
  final int diasConIncidencia;

  factory EmpleadoTablero.fromJson(Map<String, dynamic> j) => EmpleadoTablero(
        nombre: j['nombre'] as String,
        area: j['area'] as String,
        verificaciones: j['verificaciones'] as int,
        porcentaje: (j['porcentaje'] as num?)?.toDouble(),
        diasConIncidencia: (j['diasConIncidencia'] as List<dynamic>).length,
      );
}

/// GET /api/tableros/resumen (los mismos indicadores del panel).
class Tableros {
  Tableros({
    required this.totalVerificaciones,
    required this.totalIncumplimientos,
    required this.porArea,
    required this.porHora,
    required this.porDia,
    required this.faltas,
    required this.empleados,
  });

  final int totalVerificaciones;
  final int totalIncumplimientos;
  final List<Porcentaje> porArea;
  final List<Porcentaje> porHora;
  final List<Porcentaje> porDia;
  final List<Falta> faltas;
  final List<EmpleadoTablero> empleados;

  double? get porcentajeTotal => totalVerificaciones == 0
      ? null
      : 100.0 * (totalVerificaciones - totalIncumplimientos) / totalVerificaciones;

  factory Tableros.fromJson(Map<String, dynamic> j) {
    List<Porcentaje> lista(String clave) =>
        (j[clave] as List<dynamic>).map((p) => Porcentaje.fromJson(p as Map<String, dynamic>)).toList();
    return Tableros(
      totalVerificaciones: j['totalVerificaciones'] as int,
      totalIncumplimientos: j['totalIncumplimientos'] as int,
      porArea: lista('porArea'),
      porHora: lista('porHora'),
      porDia: lista('porDia'),
      faltas: (j['faltas'] as List<dynamic>).map((f) => Falta.fromJson(f as Map<String, dynamic>)).toList(),
      empleados:
          (j['empleados'] as List<dynamic>).map((e) => EmpleadoTablero.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }
}

DateTime? _fecha(Object? valor) => valor == null ? null : DateTime.parse(valor as String);
