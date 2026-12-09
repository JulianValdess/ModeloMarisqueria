using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using PanelHigiene.Datos;
using PanelHigiene.Pages.Registros;
using PanelHigiene.Servicios;

namespace PanelHigiene.Api;

/// <summary>Verificar desde la app (en piso, con el celular) y consultar una verificación.</summary>
[ApiController]
[Route("api/verificaciones")]
[Tags("Verificaciones")]
public class VerificacionesController(
    ContextoHigiene bd,
    ServicioVerificacion verificacion,
    AlmacenEvidencias evidencias,
    ILogger<VerificacionesController> logger) : ControllerBase
{
    public const string DispositivoPorDefecto = "App móvil";

    /// <summary>Verifica el equipo de un empleado con las fotos que manda la app.</summary>
    /// <remarks>
    /// Hace lo mismo que la Estación: manda los cuadros al servicio de detección, cruza lo detectado con
    /// lo que exige el área del empleado y guarda la verificación con su imagen anotada. La app nunca
    /// llama al servicio de Python directamente.
    ///
    /// Si el servicio de detección no responde, devuelve 503 y **no se guarda nada**: no se registra
    /// que alguien cumplió sin haberlo verificado.
    /// </remarks>
    /// <param name="solicitud">Número de empleado, dispositivo (opcional) e imágenes (1 a 10, campo «imagenes» repetido).</param>
    /// <param name="ct">Cancelación.</param>
    /// <response code="201">Verificación hecha y guardada.</response>
    /// <response code="400">Faltan datos o imágenes, sobran, o alguna no es una imagen válida. No se guarda nada.</response>
    /// <response code="404">No existe ese número de empleado.</response>
    /// <response code="409">El empleado está dado de baja.</response>
    /// <response code="503">El servicio de detección no está disponible. No se guardó nada.</response>
    [HttpPost]
    [Consumes("multipart/form-data")]
    [Produces("application/json")]
    [RequestSizeLimit(30_000_000)]
    [ProducesResponseType<ResultadoVerificacionDto>(StatusCodes.Status201Created)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status503ServiceUnavailable)]
    public async Task<ActionResult<ResultadoVerificacionDto>> Verificar([FromForm] SolicitudVerificacion solicitud, CancellationToken ct)
    {
        if (solicitud.Imagenes.Count is 0 or > ServicioVerificacion.MaxCuadros)
            return Problem(statusCode: 400, title: "Imágenes no válidas",
                detail: $"Mande de 1 a {ServicioVerificacion.MaxCuadros} imágenes en el campo «imagenes».");

        var numero = solicitud.NumeroEmpleado!.Trim();
        var empleado = await bd.Empleados
            .Include(e => e.Area).ThenInclude(a => a!.Requisitos)
            .FirstOrDefaultAsync(e => e.NumeroEmpleado == numero, ct);
        if (empleado is null)
            return Problem(statusCode: 404, title: "Empleado no encontrado", detail: $"No existe el número de empleado {numero}.");
        if (!empleado.Activo)
            return Problem(statusCode: 409, title: "Empleado dado de baja", detail: $"El empleado {numero} está dado de baja y no puede verificarse.");

        VerificacionHecha hecha;
        try
        {
            hecha = await verificacion.VerificarAsync(empleado,
                string.IsNullOrWhiteSpace(solicitud.Dispositivo) ? DispositivoPorDefecto : solicitud.Dispositivo,
                solicitud.Imagenes, ct);
        }
        catch (ImagenesNoValidas e)
        {
            return Problem(statusCode: 400, title: "Imágenes no válidas", detail: e.Message + " No se guardó ningún registro.");
        }
        catch (ServicioDeteccionNoDisponible e)
        {
            logger.LogWarning("Verificacion desde la app sin registrar: {Motivo}", e.Message);
            return Problem(statusCode: 503, title: "Servicio de detección no disponible",
                detail: "No se pudo revisar el equipo en este momento. No se guardó ningún registro. Intente de nuevo.");
        }

        var v = hecha.Verificacion;
        var dto = new ResultadoVerificacionDto(
            v.Id, hecha.Resultado.Cumple, Mapeo.Empleado(empleado),
            hecha.Resultado.Faltan.Select(c => c.ToString()).ToList(),
            EvaluadorCumplimiento.UnirConY(hecha.Resultado.Faltan),
            hecha.MensajeVoz,
            v.Detalles.OrderBy(d => d.Clase).Select(d => new PrendaDto(d.Clase.ToString(), d.Obligatoria, d.Detectado, d.Confianza)).ToList(),
            v.UmbralUsado, v.VersionModelo, v.CuadrosEvaluados, v.FechaHora, Mapeo.UrlImagen(v.Id));

        return CreatedAtAction(nameof(Obtener), new { id = v.Id }, dto);
    }

    /// <summary>Registros de TODOS los empleados, lo más reciente primero, paginados.</summary>
    /// <remarks>
    /// Usa los mismos filtros que la pantalla de Registros del panel. La app lo muestra solo a supervisores.
    /// Como el sistema no tiene contraseñas, la API no comprueba quién la llama.
    /// </remarks>
    /// <param name="desde">Desde esta fecha (yyyy-MM-dd), opcional.</param>
    /// <param name="hasta">Hasta esta fecha, incluida (yyyy-MM-dd), opcional.</param>
    /// <param name="empleado">Número (empieza con) o parte del nombre, opcional.</param>
    /// <param name="areaId">Solo esta área (opcional).</param>
    /// <param name="resultado">«cumple», «no-cumple» o vacío (todos).</param>
    /// <param name="pagina">Página, desde 1.</param>
    /// <param name="tamanoPagina">Elementos por página (1 a 100).</param>
    /// <param name="ct">Cancelación.</param>
    /// <response code="200">Una página de registros.</response>
    /// <response code="400">Página o tamaño fuera de rango.</response>
    [HttpGet]
    [Produces("application/json")]
    [ProducesResponseType<PaginaDto<RegistroDto>>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<PaginaDto<RegistroDto>>> Listar(DateOnly? desde, DateOnly? hasta, string? empleado,
        int? areaId, string? resultado, int pagina = 1, int tamanoPagina = 20, CancellationToken ct = default)
    {
        if (pagina < 1 || tamanoPagina is < 1 or > EmpleadosController.TamanoPaginaMaximo)
            return Problem(statusCode: 400, title: "Paginación no válida",
                detail: $"La página empieza en 1 y el tamaño va de 1 a {EmpleadosController.TamanoPaginaMaximo}.");

        var filtro = new FiltroRegistros { Desde = desde, Hasta = hasta, Empleado = empleado, Area = areaId, Resultado = resultado };
        var consulta = filtro.Aplicar(bd.Verificaciones.AsNoTracking());

        var total = await consulta.CountAsync(ct);
        var elementos = await consulta
            .OrderByDescending(v => v.FechaHora).ThenByDescending(v => v.Id)
            .Skip((pagina - 1) * tamanoPagina).Take(tamanoPagina)
            .Include(v => v.Detalles)
            .Include(v => v.Empleado).ThenInclude(e => e!.Area)
            .ToListAsync(ct);

        return new PaginaDto<RegistroDto>(pagina, tamanoPagina, total,
            (int)Math.Ceiling(total / (double)tamanoPagina), elementos.Select(Mapeo.Registro).ToList());
    }

    /// <summary>Una verificación por su folio.</summary>
    /// <param name="id">Folio de la verificación.</param>
    /// <param name="ct">Cancelación.</param>
    /// <response code="200">La verificación.</response>
    /// <response code="404">No existe.</response>
    [HttpGet("{id:int}")]
    [Produces("application/json")]
    [ProducesResponseType<VerificacionDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<VerificacionDto>> Obtener(int id, CancellationToken ct)
    {
        var v = await bd.Verificaciones.AsNoTracking().Include(x => x.Detalles).FirstOrDefaultAsync(x => x.Id == id, ct);
        return v is null
            ? Problem(statusCode: 404, title: "Verificación no encontrada", detail: $"No existe la verificación {id}.")
            : Mapeo.Verificacion(v);
    }

    /// <summary>Imagen anotada de una verificación (JPEG): la evidencia con las cajas dibujadas.</summary>
    /// <param name="id">Folio de la verificación.</param>
    /// <param name="ct">Cancelación.</param>
    /// <response code="200">La imagen.</response>
    /// <response code="404">No existe la verificación o su imagen.</response>
    [HttpGet("{id:int}/imagen")]
    [Produces("image/jpeg")]
    [ProducesResponseType<FileResult>(StatusCodes.Status200OK, "image/jpeg")]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Imagen(int id, CancellationToken ct)
    {
        var relativa = await bd.Verificaciones.Where(v => v.Id == id).Select(v => v.RutaImagenAnotada).FirstOrDefaultAsync(ct);
        var ruta = evidencias.RutaCompleta(relativa);
        if (ruta is null)
            return NotFound();
        Response.Headers.CacheControl = "private, max-age=3600";
        return PhysicalFile(ruta, "image/jpeg");
    }
}
