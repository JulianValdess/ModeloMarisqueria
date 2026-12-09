// Respuestas de la API para "Supervision" y "Estadisticas".

/// Un area, para los filtros (GET /api/areas).
class Area {
  Area({required this.id, required this.nombre});

  final int id;
  final String nombre;

  factory Area.fromJson(Map<String, dynamic> j) => Area(id: j['id'] as int, nombre: j['nombre'] as String);
}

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
  EmpleadoTablero({
    required this.numeroEmpleado,
    required this.nombre,
    required this.area,
    required this.verificaciones,
    required this.cumplen,
    this.porcentaje,
    required this.diasConIncidencia,
  });

  final String numeroEmpleado;
  final String nombre;
  final String area;
  final int verificaciones;
  final int cumplen;
  final double? porcentaje;
  final int diasConIncidencia;

  factory EmpleadoTablero.fromJson(Map<String, dynamic> j) => EmpleadoTablero(
        numeroEmpleado: j['numeroEmpleado'] as String,
        nombre: j['nombre'] as String,
        area: j['area'] as String,
        verificaciones: j['verificaciones'] as int,
        cumplen: j['cumplen'] as int,
        porcentaje: (j['porcentaje'] as num?)?.toDouble(),
        diasConIncidencia: (j['diasConIncidencia'] as List<dynamic>).length,
      );
}

/// Las tarjetas de Tableros: de hoy si hoy esta en el periodo; si no, de su ultimo dia.
class Tarjetas {
  Tarjetas({
    required this.verificaciones,
    required this.cumplen,
    this.porcentaje,
    required this.empleadosActivos,
    required this.sinVerificar,
    required this.noHanCumplido,
  });

  final int verificaciones;
  final int cumplen;
  final double? porcentaje;
  final int empleadosActivos;
  final int sinVerificar;
  final int noHanCumplido;

  int get pendientes => sinVerificar + noHanCumplido;

  factory Tarjetas.fromJson(Map<String, dynamic> j) => Tarjetas(
        verificaciones: j['verificaciones'] as int,
        cumplen: j['cumplen'] as int,
        porcentaje: (j['porcentaje'] as num?)?.toDouble(),
        empleadosActivos: j['empleadosActivos'] as int,
        sinVerificar: j['sinVerificar'] as int,
        noHanCumplido: j['noHanCumplido'] as int,
      );
}

/// GET /api/tableros/resumen (los mismos indicadores del panel).
class Tableros {
  Tableros({
    required this.tarjetas,
    required this.totalVerificaciones,
    required this.totalIncumplimientos,
    required this.porArea,
    required this.porHora,
    required this.porDia,
    required this.faltas,
    required this.empleados,
  });

  final Tarjetas tarjetas;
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
      tarjetas: Tarjetas.fromJson(j['tarjetas'] as Map<String, dynamic>),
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
