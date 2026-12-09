// Respuestas de la API para "Mi historial" y para el resultado de una verificacion.

/// Una prenda dentro de una verificacion.
class Prenda {
  Prenda({required this.clase, required this.obligatoria, required this.detectada, this.confianza});

  final String clase;
  final bool obligatoria;
  final bool detectada;
  final double? confianza;

  factory Prenda.fromJson(Map<String, dynamic> j) => Prenda(
        clase: j['clase'] as String,
        obligatoria: j['obligatoria'] as bool,
        detectada: j['detectada'] as bool,
        confianza: (j['confianza'] as num?)?.toDouble(),
      );
}

/// Una verificacion del historial (GET .../verificaciones y GET /api/verificaciones/{id}).
class Verificacion {
  Verificacion({
    required this.id,
    required this.fechaHora,
    required this.cumple,
    required this.faltaron,
    required this.prendas,
    required this.umbral,
    required this.versionModelo,
    required this.dispositivo,
    required this.imagenUrl,
  });

  final int id;
  final DateTime fechaHora;
  final bool cumple;
  final List<String> faltaron;
  final List<Prenda> prendas;

  /// Confianza minima que se uso (0 a 1).
  final double umbral;
  final String versionModelo;
  final String dispositivo;

  /// Relativa al panel, p. ej. /api/verificaciones/5/imagen.
  final String imagenUrl;

  factory Verificacion.fromJson(Map<String, dynamic> j) => Verificacion(
        id: j['id'] as int,
        fechaHora: DateTime.parse(j['fechaHora'] as String),
        cumple: j['cumple'] as bool,
        faltaron: (j['faltaron'] as List<dynamic>).cast<String>(),
        prendas: (j['prendas'] as List<dynamic>).map((p) => Prenda.fromJson(p as Map<String, dynamic>)).toList(),
        umbral: (j['umbral'] as num).toDouble(),
        versionModelo: j['versionModelo'] as String,
        dispositivo: j['dispositivo'] as String,
        imagenUrl: j['imagenUrl'] as String,
      );
}

/// Una pagina de verificaciones.
class PaginaVerificaciones {
  PaginaVerificaciones({required this.pagina, required this.totalPaginas, required this.total, required this.elementos});

  final int pagina;
  final int totalPaginas;
  final int total;
  final List<Verificacion> elementos;

  bool get hayMas => pagina < totalPaginas;

  factory PaginaVerificaciones.fromJson(Map<String, dynamic> j) => PaginaVerificaciones(
        pagina: j['pagina'] as int,
        totalPaginas: j['totalPaginas'] as int,
        total: j['total'] as int,
        elementos:
            (j['elementos'] as List<dynamic>).map((v) => Verificacion.fromJson(v as Map<String, dynamic>)).toList(),
      );
}

/// Un registro de la lista de todos los empleados: de quien es y su verificacion.
class Registro {
  Registro({required this.numeroEmpleado, required this.nombre, required this.area, required this.verificacion});

  final String numeroEmpleado;
  final String nombre;
  final String area;
  final Verificacion verificacion;

  factory Registro.fromJson(Map<String, dynamic> j) => Registro(
        numeroEmpleado: j['numeroEmpleado'] as String,
        nombre: j['nombre'] as String,
        area: j['area'] as String,
        verificacion: Verificacion.fromJson(j['verificacion'] as Map<String, dynamic>),
      );
}

/// Una pagina de registros (GET /api/verificaciones).
class PaginaRegistros {
  PaginaRegistros({required this.pagina, required this.totalPaginas, required this.total, required this.elementos});

  final int pagina;
  final int totalPaginas;
  final int total;
  final List<Registro> elementos;

  bool get hayMas => pagina < totalPaginas;

  factory PaginaRegistros.fromJson(Map<String, dynamic> j) => PaginaRegistros(
        pagina: j['pagina'] as int,
        totalPaginas: j['totalPaginas'] as int,
        total: j['total'] as int,
        elementos: (j['elementos'] as List<dynamic>).map((r) => Registro.fromJson(r as Map<String, dynamic>)).toList(),
      );
}

/// Como va hoy: "paso", "noHaCumplido" o "sinVerificar".
enum EstadoHoy { paso, noHaCumplido, sinVerificar }

EstadoHoy estadoDesdeTexto(String texto) => switch (texto) {
      'paso' => EstadoHoy.paso,
      'noHaCumplido' => EstadoHoy.noHaCumplido,
      _ => EstadoHoy.sinVerificar,
    };

/// GET /api/empleados/{numero}/resumen
class ResumenEmpleado {
  ResumenEmpleado({
    required this.rachaDias,
    required this.mesVerificaciones,
    required this.mesCumplen,
    required this.mesPorcentaje,
    required this.hoyEstado,
    required this.hoyVerificaciones,
    required this.hoyUltima,
    required this.hoyFaltaronEnLaUltima,
  });

  final int rachaDias;
  final int mesVerificaciones;
  final int mesCumplen;
  final double? mesPorcentaje;
  final EstadoHoy hoyEstado;
  final int hoyVerificaciones;
  final DateTime? hoyUltima;
  final List<String> hoyFaltaronEnLaUltima;

  factory ResumenEmpleado.fromJson(Map<String, dynamic> j) {
    final mes = j['mes'] as Map<String, dynamic>;
    final hoy = j['hoy'] as Map<String, dynamic>;
    final ultima = hoy['ultimaVerificacion'] as String?;
    return ResumenEmpleado(
      rachaDias: j['rachaDias'] as int,
      mesVerificaciones: mes['verificaciones'] as int,
      mesCumplen: mes['cumplen'] as int,
      mesPorcentaje: (mes['porcentaje'] as num?)?.toDouble(),
      hoyEstado: estadoDesdeTexto(hoy['estado'] as String),
      hoyVerificaciones: hoy['verificaciones'] as int,
      hoyUltima: ultima == null ? null : DateTime.parse(ultima),
      hoyFaltaronEnLaUltima: (hoy['faltaronEnLaUltima'] as List<dynamic>).cast<String>(),
    );
  }
}

/// Lo que devuelve POST /api/verificaciones.
class ResultadoVerificacion {
  ResultadoVerificacion({
    required this.id,
    required this.cumple,
    required this.nombre,
    required this.faltan,
    required this.faltanTexto,
    required this.mensajeVoz,
    required this.prendas,
    required this.imagenUrl,
  });

  final int id;
  final bool cumple;
  final String nombre;
  final List<String> faltan;
  final String faltanTexto;
  final String mensajeVoz;
  final List<Prenda> prendas;
  final String imagenUrl;

  factory ResultadoVerificacion.fromJson(Map<String, dynamic> j) => ResultadoVerificacion(
        id: j['id'] as int,
        cumple: j['cumple'] as bool,
        nombre: (j['empleado'] as Map<String, dynamic>)['nombre'] as String,
        faltan: (j['faltan'] as List<dynamic>).cast<String>(),
        faltanTexto: j['faltanTexto'] as String,
        mensajeVoz: j['mensajeVoz'] as String,
        prendas: (j['prendas'] as List<dynamic>).map((p) => Prenda.fromJson(p as Map<String, dynamic>)).toList(),
        imagenUrl: j['imagenUrl'] as String,
      );
}
