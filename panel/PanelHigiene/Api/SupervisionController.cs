using Microsoft.AspNetCore.Mvc;
using PanelHigiene.Servicios;

namespace PanelHigiene.Api;

/// <summary>Para el supervisor: quién ya pasó el chequeo hoy.</summary>
[ApiController]
[Route("api/supervision")]
[Produces("application/json")]
[Tags("Supervisión")]
public class SupervisionController(IndicadoresTableros indicadores) : ControllerBase
{
    public const string NotaTurnos =
        "No hay turnos en el sistema: se revisan todos los empleados activos (del área, si se filtra) durante el día de hoy.";

    /// <summary>Quiénes ya pasaron el chequeo hoy y quiénes no.</summary>
    /// <remarks>
    /// Como el sistema no maneja turnos, «el turno actual» son todos los empleados activos durante el día
    /// de hoy. «Pasaron» = tienen al menos una verificación que cumplió; «noHanCumplido» = se verificaron
    /// pero ninguna cumplió; «sinVerificar» = no se han verificado.
    /// </remarks>
    /// <param name="areaId">Solo esta área (opcional).</param>
    /// <param name="ct">Cancelación.</param>
    /// <response code="200">Las tres listas.</response>
    [HttpGet("turno-actual")]
    [ProducesResponseType<TurnoActualDto>(StatusCodes.Status200OK)]
    public async Task<TurnoActualDto> TurnoActual(int? areaId, CancellationToken ct)
    {
        var hoy = DateOnly.FromDateTime(DateTime.Today);
        var chequeo = await indicadores.ChequeoDelDiaAsync(hoy, areaId, ct);

        List<ChequeoDto> De(EstadoChequeo estado) => chequeo.Where(c => c.Estado == estado)
            .Select(c => new ChequeoDto(c.Numero, c.Nombre, c.Area, c.Verificaciones, c.HoraQuePaso, c.UltimaVerificacion,
                c.FaltaronEnLaUltima.Select(p => p.ToString()).ToList()))
            .ToList();

        var pasaron = De(EstadoChequeo.Paso);
        var noHanCumplido = De(EstadoChequeo.NoHaCumplido);
        var sinVerificar = De(EstadoChequeo.SinVerificar);
        return new TurnoActualDto(hoy, NotaTurnos,
            new TotalesTurnoDto(chequeo.Count, pasaron.Count, noHanCumplido.Count, sinVerificar.Count),
            pasaron, noHanCumplido, sinVerificar);
    }
}
