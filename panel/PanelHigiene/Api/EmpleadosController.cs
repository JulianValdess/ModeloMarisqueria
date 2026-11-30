using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using PanelHigiene.Datos;
using PanelHigiene.Modelos;
using PanelHigiene.Servicios;

namespace PanelHigiene.Api;

/// <summary>Datos, historial y resumen de un empleado (por su número).</summary>
[ApiController]
[Route("api/empleados")]
[Produces("application/json")]
[Tags("Empleados")]
public class EmpleadosController(ContextoHigiene bd) : ControllerBase
{
    public const int TamanoPaginaMaximo = 100;

    /// <summary>Datos del empleado y las prendas que exige su área.</summary>
    /// <param name="numeroEmpleado">Número del empleado, p. ej. 1001.</param>
    /// <param name="ct">Cancelación.</param>
    /// <response code="200">El empleado (también si está dado de baja: ver «activo»).</response>
    /// <response code="404">No existe ese número.</response>
    [HttpGet("{numeroEmpleado}")]
    [ProducesResponseType<EmpleadoDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<EmpleadoDto>> Obtener(string numeroEmpleado, CancellationToken ct)
    {
        var empleado = await bd.Empleados.AsNoTracking()
            .Include(e => e.Area).ThenInclude(a => a!.Requisitos)
            .FirstOrDefaultAsync(e => e.NumeroEmpleado == numeroEmpleado.Trim(), ct);
        return empleado is null ? NoExiste(numeroEmpleado) : Mapeo.Empleado(empleado);
    }

    /// <summary>Historial de verificaciones del empleado, lo más reciente primero, paginado.</summary>
    /// <param name="numeroEmpleado">Número del empleado.</param>
    /// <param name="desde">Desde esta fecha (yyyy-MM-dd), opcional.</param>
    /// <param name="hasta">Hasta esta fecha, incluida (yyyy-MM-dd), opcional.</param>
    /// <param name="pagina">Página, desde 1.</param>
    /// <param name="tamanoPagina">Elementos por página (1 a 100).</param>
    /// <param name="ct">Cancelación.</param>
    /// <response code="200">Una página del historial.</response>
    /// <response code="400">Página o tamaño fuera de rango.</response>
    /// <response code="404">No existe ese número.</response>
    [HttpGet("{numeroEmpleado}/verificaciones")]
    [ProducesResponseType<PaginaDto<VerificacionDto>>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<PaginaDto<VerificacionDto>>> Verificaciones(string numeroEmpleado,
        DateOnly? desde, DateOnly? hasta, int pagina = 1, int tamanoPagina = 20, CancellationToken ct = default)
    {
        if (pagina < 1 || tamanoPagina is < 1 or > TamanoPaginaMaximo)
            return Problem(statusCode: 400, title: "Paginación no válida",
                detail: $"La página empieza en 1 y el tamaño va de 1 a {TamanoPaginaMaximo}.");

        var id = await IdAsync(numeroEmpleado, ct);
        if (id is null)
            return NoExiste(numeroEmpleado);

        var consulta = bd.Verificaciones.AsNoTracking().Where(v => v.EmpleadoId == id);
        if (desde > hasta)
            (desde, hasta) = (hasta, desde);
        if (desde is { } d)
            consulta = consulta.Where(v => v.FechaHora >= d.ToDateTime(TimeOnly.MinValue));
        if (hasta is { } h)
            consulta = consulta.Where(v => v.FechaHora < h.AddDays(1).ToDateTime(TimeOnly.MinValue));

        var total = await consulta.CountAsync(ct);
        var elementos = await consulta
            .OrderByDescending(v => v.FechaHora).ThenByDescending(v => v.Id)
            .Skip((pagina - 1) * tamanoPagina).Take(tamanoPagina)
            .Include(v => v.Detalles)
            .ToListAsync(ct);

        return new PaginaDto<VerificacionDto>(pagina, tamanoPagina, total,
            (int)Math.Ceiling(total / (double)tamanoPagina), elementos.Select(Mapeo.Verificacion).ToList());
    }

    /// <summary>Racha de días cumpliendo, cumplimiento del mes y resultado de hoy.</summary>
    /// <remarks>
    /// Racha: días seguidos (hacia atrás desde hoy) en que su **última** verificación del día cumplió.
    /// Si en una revisión a media jornada le faltó algo y lo corrigió, el día cuenta; si no lo corrigió,
    /// ese día corta la racha. Hoy no la corta aunque su última haya fallado (todavía puede corregirlo).
    /// Los días en que no se verificó no la cortan ni la suman (no hay turnos en el sistema).
    /// </remarks>
    /// <param name="numeroEmpleado">Número del empleado.</param>
    /// <param name="ct">Cancelación.</param>
    /// <response code="200">El resumen.</response>
    /// <response code="404">No existe ese número.</response>
    [HttpGet("{numeroEmpleado}/resumen")]
    [ProducesResponseType<ResumenEmpleadoDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<ResumenEmpleadoDto>> Resumen(string numeroEmpleado, CancellationToken ct)
    {
        var empleado = await bd.Empleados.AsNoTracking()
            .Where(e => e.NumeroEmpleado == numeroEmpleado.Trim())
            .Select(e => new { e.Id, e.NumeroEmpleado, e.Nombre })
            .FirstOrDefaultAsync(ct);
        if (empleado is null)
            return NoExiste(numeroEmpleado);

        var hoy = DateOnly.FromDateTime(DateTime.Today);
        var suyas = bd.Verificaciones.AsNoTracking().Where(v => v.EmpleadoId == empleado.Id);

        // Racha: un renglon por dia verificado con el resultado de su ULTIMA verificacion (el ultimo ano basta).
        var haceUnAno = hoy.AddYears(-1).ToDateTime(TimeOnly.MinValue);
        var dias = await suyas.Where(v => v.FechaHora >= haceUnAno)
            .GroupBy(v => v.FechaHora.Date)
            .Select(g => new
            {
                Dia = g.Key,
                UltimaCumplio = g.OrderByDescending(v => v.FechaHora).ThenByDescending(v => v.Id).Select(v => v.Cumple).First(),
            })
            .ToListAsync(ct);
        var racha = Racha.DiasSeguidosCumpliendo(dias.Select(x => (DateOnly.FromDateTime(x.Dia), x.UltimaCumplio)), hoy);

        // Mes en curso.
        var inicioMes = new DateTime(hoy.Year, hoy.Month, 1);
        var delMes = suyas.Where(v => v.FechaHora >= inicioMes);
        var mesTotal = await delMes.CountAsync(ct);
        var mesCumplen = await delMes.CountAsync(v => v.Cumple, ct);

        // Hoy.
        var inicioHoy = hoy.ToDateTime(TimeOnly.MinValue);
        var deHoy = suyas.Where(v => v.FechaHora >= inicioHoy);
        var hoyTotal = await deHoy.CountAsync(ct);
        var hoyPaso = await deHoy.AnyAsync(v => v.Cumple, ct);
        var ultima = await deHoy.OrderByDescending(v => v.FechaHora).ThenByDescending(v => v.Id)
            .Select(v => new
            {
                v.FechaHora,
                v.Cumple,
                Faltaron = v.Detalles.Where(d => d.Obligatoria && !d.Detectado).Select(d => d.Clase).ToList(),
            })
            .FirstOrDefaultAsync(ct);
        var estado = hoyPaso ? EstadoChequeo.Paso : hoyTotal > 0 ? EstadoChequeo.NoHaCumplido : EstadoChequeo.SinVerificar;

        return new ResumenEmpleadoDto(empleado.NumeroEmpleado, empleado.Nombre, racha,
            new ResumenMesDto(mesTotal, mesCumplen, mesTotal == 0 ? null : Math.Round(100.0 * mesCumplen / mesTotal, 1)),
            new ResumenHoyDto(Estado(estado), hoyTotal, ultima?.FechaHora, ultima?.Cumple,
                (ultima?.Faltaron ?? []).Order().Select(c => c.ToString()).ToList()));
    }

    private Task<int?> IdAsync(string numero, CancellationToken ct) =>
        bd.Empleados.Where(e => e.NumeroEmpleado == numero.Trim()).Select(e => (int?)e.Id).FirstOrDefaultAsync(ct);

    private ObjectResult NoExiste(string numero) =>
        Problem(statusCode: 404, title: "Empleado no encontrado", detail: $"No existe el número de empleado {numero.Trim()}.");

    /// <summary>El estado en el mismo formato que los enums del JSON (camelCase).</summary>
    internal static string Estado(EstadoChequeo e) => System.Text.Json.JsonNamingPolicy.CamelCase.ConvertName(e.ToString());
}
