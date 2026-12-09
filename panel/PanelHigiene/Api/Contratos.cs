using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;

namespace PanelHigiene.Api;

// Formas del JSON de la API (lo que recibe y devuelve). Los comentarios /// salen en Swagger.
// Prendas siempre en minusculas: "gorra", "cubrebocas", "mandil". Fechas y horas: locales.

/// <summary>Un empleado y lo que exige su área.</summary>
/// <param name="NumeroEmpleado">Con lo que se identifica, p. ej. "1001".</param>
/// <param name="Nombre">Nombre completo.</param>
/// <param name="Puesto">Puesto.</param>
/// <param name="Activo">Falso si está dado de baja: no puede verificarse.</param>
/// <param name="Area">Su área de trabajo.</param>
/// <param name="Requisitos">Prendas obligatorias en su área, en orden: gorra, cubrebocas, mandil.</param>
/// <param name="EsSupervisor">Si la app le muestra Supervisión, Registros, Estadísticas y Verificar.</param>
public record EmpleadoDto(string NumeroEmpleado, string Nombre, string Puesto, bool Activo, AreaDto Area,
    IReadOnlyList<string> Requisitos, bool EsSupervisor);

/// <summary>Un área.</summary>
public record AreaDto(int Id, string Nombre);

/// <summary>Una página de resultados.</summary>
/// <param name="Pagina">Página actual (empieza en 1).</param>
/// <param name="TamanoPagina">Cuántos elementos trae cada página.</param>
/// <param name="Total">Total de elementos con los filtros.</param>
/// <param name="TotalPaginas">Total de páginas.</param>
/// <param name="Elementos">Los elementos de esta página.</param>
public record PaginaDto<T>(int Pagina, int TamanoPagina, int Total, int TotalPaginas, IReadOnlyList<T> Elementos);

/// <summary>Una verificación del historial.</summary>
/// <param name="Id">Folio de la verificación.</param>
/// <param name="FechaHora">Fecha y hora local.</param>
/// <param name="Cumple">Verdadero si traía todas las prendas que exigía su área.</param>
/// <param name="Faltaron">Prendas que su área exigía y no se detectaron.</param>
/// <param name="Prendas">Resultado de cada prenda.</param>
/// <param name="Umbral">Confianza mínima que se usó (0 a 1).</param>
/// <param name="VersionModelo">Versión del modelo que la evaluó.</param>
/// <param name="Dispositivo">Desde dónde se hizo (estación o app).</param>
/// <param name="ImagenUrl">Imagen anotada (evidencia), relativa a la dirección del panel.</param>
public record VerificacionDto(int Id, DateTime FechaHora, bool Cumple, IReadOnlyList<string> Faltaron,
    IReadOnlyList<PrendaDto> Prendas, decimal Umbral, string VersionModelo, string Dispositivo, string ImagenUrl);

/// <summary>Un registro de la lista de todos los empleados: de quién es y su verificación.</summary>
/// <param name="NumeroEmpleado">Número de quien se verificó.</param>
/// <param name="Nombre">Su nombre.</param>
/// <param name="Area">Su área actual.</param>
/// <param name="Verificacion">La verificación, igual que en su historial.</param>
public record RegistroDto(string NumeroEmpleado, string Nombre, string Area, VerificacionDto Verificacion);

/// <summary>Resultado de una prenda en una verificación.</summary>
/// <param name="Clase">gorra, cubrebocas o mandil.</param>
/// <param name="Obligatoria">Si su área la exigía en ese momento.</param>
/// <param name="Detectada">Si el modelo la detectó.</param>
/// <param name="Confianza">Confianza del modelo (0 a 1).</param>
public record PrendaDto(string Clase, bool Obligatoria, bool Detectada, decimal? Confianza);

/// <summary>Resumen de un empleado para la pantalla de inicio de la app.</summary>
/// <param name="NumeroEmpleado">Su número.</param>
/// <param name="Nombre">Su nombre.</param>
/// <param name="RachaDias">Días seguidos en que su última verificación del día cumplió. Hoy no la corta aunque haya fallado (aún puede corregirlo); los días sin verificar no la cortan.</param>
/// <param name="Mes">Cumplimiento del mes en curso.</param>
/// <param name="Hoy">Cómo va hoy.</param>
public record ResumenEmpleadoDto(string NumeroEmpleado, string Nombre, int RachaDias, ResumenMesDto Mes, ResumenHoyDto Hoy);

/// <summary>Cumplimiento del mes en curso (del día 1 a hoy).</summary>
/// <param name="Verificaciones">Verificaciones del mes.</param>
/// <param name="Cumplen">Cuántas cumplieron.</param>
/// <param name="Porcentaje">Porcentaje (0 a 100); null si no hubo verificaciones.</param>
public record ResumenMesDto(int Verificaciones, int Cumplen, double? Porcentaje);

/// <summary>El resultado de hoy.</summary>
/// <param name="Estado">paso (ya cumplió), noHaCumplido (se verificó pero no cumplió) o sinVerificar.</param>
/// <param name="Verificaciones">Verificaciones de hoy.</param>
/// <param name="UltimaVerificacion">Hora de la última verificación de hoy.</param>
/// <param name="UltimaCumple">Si la última verificación de hoy cumplió.</param>
/// <param name="FaltaronEnLaUltima">Prendas que faltaron en la última verificación de hoy.</param>
public record ResumenHoyDto(string Estado, int Verificaciones, DateTime? UltimaVerificacion, bool? UltimaCumple, IReadOnlyList<string> FaltaronEnLaUltima);

/// <summary>Quién ya pasó el chequeo hoy y quién no.</summary>
/// <param name="Fecha">Día que se revisa (hoy).</param>
/// <param name="Nota">Cómo se calcula: no hay turnos en el sistema.</param>
/// <param name="Totales">Cuántos hay en cada grupo.</param>
/// <param name="Pasaron">Tienen al menos una verificación que cumplió.</param>
/// <param name="NoHanCumplido">Se verificaron, pero ninguna verificación cumplió.</param>
/// <param name="SinVerificar">No se han verificado.</param>
public record TurnoActualDto(DateOnly Fecha, string Nota, TotalesTurnoDto Totales,
    IReadOnlyList<ChequeoDto> Pasaron, IReadOnlyList<ChequeoDto> NoHanCumplido, IReadOnlyList<ChequeoDto> SinVerificar);

/// <summary>Cuántos empleados hay en cada grupo.</summary>
public record TotalesTurnoDto(int Activos, int Pasaron, int NoHanCumplido, int SinVerificar);

/// <summary>Un empleado en la lista de supervisión.</summary>
/// <param name="NumeroEmpleado">Su número.</param>
/// <param name="Nombre">Su nombre.</param>
/// <param name="Area">Su área.</param>
/// <param name="Verificaciones">Verificaciones de hoy.</param>
/// <param name="HoraQuePaso">Hora de su primera verificación que cumplió.</param>
/// <param name="UltimaVerificacion">Hora de su última verificación.</param>
/// <param name="FaltaronEnLaUltima">Prendas que faltaron en su última verificación.</param>
public record ChequeoDto(string NumeroEmpleado, string Nombre, string Area, int Verificaciones,
    DateTime? HoraQuePaso, DateTime? UltimaVerificacion, IReadOnlyList<string> FaltaronEnLaUltima);

/// <summary>Los mismos indicadores de la pantalla de Tableros.</summary>
/// <param name="Desde">Inicio del periodo.</param>
/// <param name="Hasta">Fin del periodo (incluido).</param>
/// <param name="Area">Área filtrada; null = todas.</param>
/// <param name="TotalVerificaciones">Verificaciones del periodo.</param>
/// <param name="TotalIncumplimientos">Verificaciones que no cumplieron.</param>
/// <param name="Tarjetas">Las tarjetas de arriba (del día de hoy si está en el periodo; si no, del último día).</param>
/// <param name="PorDia">Cumplimiento por día (todos los días del periodo; porcentaje null = sin verificaciones).</param>
/// <param name="PorArea">Cumplimiento por área.</param>
/// <param name="PorHora">Cumplimiento por hora del día.</param>
/// <param name="Faltas">Qué prenda falta más, de más a menos.</param>
/// <param name="Empleados">Cumplimiento por empleado, del menor al mayor.</param>
public record TablerosDto(DateOnly Desde, DateOnly Hasta, AreaDto? Area, int TotalVerificaciones, int TotalIncumplimientos,
    TarjetasDto Tarjetas, IReadOnlyList<PorcentajeDto> PorDia, IReadOnlyList<PorcentajeDto> PorArea,
    IReadOnlyList<PorcentajeDto> PorHora, IReadOnlyList<FaltaDto> Faltas, IReadOnlyList<EmpleadoTableroDto> Empleados);

/// <summary>Las tarjetas de Tableros.</summary>
/// <param name="Dia">Día al que se refieren.</param>
/// <param name="EsHoy">Si ese día es hoy.</param>
/// <param name="Verificaciones">Verificaciones de ese día.</param>
/// <param name="Cumplen">Cuántas cumplieron.</param>
/// <param name="Porcentaje">Porcentaje (0 a 100); null si no hubo.</param>
/// <param name="EmpleadosActivos">Empleados activos (del área).</param>
/// <param name="SinVerificar">Activos que no se han verificado.</param>
/// <param name="NoHanCumplido">Activos que se verificaron pero no han cumplido.</param>
public record TarjetasDto(DateOnly Dia, bool EsHoy, int Verificaciones, int Cumplen, double? Porcentaje,
    int EmpleadosActivos, int SinVerificar, int NoHanCumplido);

/// <summary>Un porcentaje de cumplimiento con su base.</summary>
/// <param name="Etiqueta">Día (yyyy-MM-dd), área u hora (00 a 23).</param>
/// <param name="Verificaciones">Cuántas verificaciones.</param>
/// <param name="Cumplen">Cuántas cumplieron.</param>
/// <param name="Porcentaje">0 a 100; null si no hubo verificaciones.</param>
public record PorcentajeDto(string Etiqueta, int Verificaciones, int Cumplen, double? Porcentaje);

/// <summary>Cuántas veces faltó una prenda.</summary>
/// <param name="Clase">gorra, cubrebocas o mandil.</param>
/// <param name="Veces">Veces que faltó (siendo obligatoria).</param>
/// <param name="PorcentajeDeIncumplimientos">En qué parte de los incumplimientos faltó (puede sumar más de 100).</param>
public record FaltaDto(string Clase, int Veces, double PorcentajeDeIncumplimientos);

/// <summary>Cumplimiento de un empleado en el periodo.</summary>
/// <param name="NumeroEmpleado">Su número.</param>
/// <param name="Nombre">Su nombre.</param>
/// <param name="Area">Su área.</param>
/// <param name="Verificaciones">Verificaciones del periodo.</param>
/// <param name="Cumplen">Cuántas cumplieron.</param>
/// <param name="Porcentaje">0 a 100; null si no se verificó.</param>
/// <param name="DiasConIncidencia">Días en que alguna verificación no cumplió.</param>
public record EmpleadoTableroDto(string NumeroEmpleado, string Nombre, string Area, int Verificaciones, int Cumplen,
    double? Porcentaje, IReadOnlyList<DateOnly> DiasConIncidencia);

/// <summary>Lo que manda la app para verificar (multipart/form-data).</summary>
public class SolicitudVerificacion
{
    /// <summary>Número del empleado que se verifica.</summary>
    [Required(ErrorMessage = "Falta el número de empleado.")]
    [RegularExpression(@"^\s*\d{1,10}\s*$", ErrorMessage = "El número de empleado lleva solo dígitos, hasta 10.")]
    [FromForm(Name = "numeroEmpleado")]
    public string? NumeroEmpleado { get; set; }

    /// <summary>Nombre del equipo (opcional), p. ej. "Celular supervisor". Por omisión, "App móvil".</summary>
    [StringLength(100, ErrorMessage = "El nombre del dispositivo es demasiado largo (máximo 100).")]
    [FromForm(Name = "dispositivo")]
    public string? Dispositivo { get; set; }

    /// <summary>Cuadros de la cámara (de 1 a 10; se recomiendan 5 en ráfaga). JPEG o PNG.</summary>
    [Required(ErrorMessage = "Faltan las imágenes.")]
    [FromForm(Name = "imagenes")]
    public List<IFormFile> Imagenes { get; set; } = [];
}

/// <summary>Resultado de una verificación recién hecha.</summary>
/// <param name="Id">Folio de la verificación guardada.</param>
/// <param name="Cumple">Verdadero si trae todas las prendas que exige su área.</param>
/// <param name="Empleado">Quién se verificó.</param>
/// <param name="Faltan">Prendas obligatorias que no se detectaron.</param>
/// <param name="FaltanTexto">Las mismas, en texto: "gorra y cubrebocas".</param>
/// <param name="MensajeVoz">Lo que la app puede decir en voz alta.</param>
/// <param name="Prendas">Resultado de cada prenda.</param>
/// <param name="Umbral">Confianza mínima que se usó.</param>
/// <param name="VersionModelo">Versión del modelo.</param>
/// <param name="CuadrosEvaluados">Cuántos cuadros se analizaron.</param>
/// <param name="FechaHora">Fecha y hora local.</param>
/// <param name="ImagenUrl">Imagen anotada (evidencia), relativa a la dirección del panel.</param>
public record ResultadoVerificacionDto(int Id, bool Cumple, EmpleadoDto Empleado, IReadOnlyList<string> Faltan, string FaltanTexto,
    string MensajeVoz, IReadOnlyList<PrendaDto> Prendas, decimal Umbral, string VersionModelo, int CuadrosEvaluados,
    DateTime FechaHora, string ImagenUrl);
