using Microsoft.AspNetCore.Mvc;
using PanelHigiene.Servicios;

namespace PanelHigiene.Api;

/// <summary>Los indicadores de la pantalla de Tableros, en JSON.</summary>
[ApiController]
[Route("api/tableros")]
[Produces("application/json")]
[Tags("Tableros")]
public class TablerosController(IndicadoresTableros indicadores) : ControllerBase
{
    /// <summary>Los mismos indicadores de la pantalla de Tableros.</summary>
    /// <remarks>
    /// Se calculan con el mismo código que la pantalla, así que dan los mismos números. Sin fechas: los
    /// últimos 30 días. Fechas al revés se acomodan y el periodo no pasa de un año.
    /// </remarks>
    /// <param name="desde">Inicio (yyyy-MM-dd), opcional.</param>
    /// <param name="hasta">Fin, incluido (yyyy-MM-dd), opcional.</param>
    /// <param name="areaId">Solo esta área (opcional).</param>
    /// <param name="ct">Cancelación.</param>
    /// <response code="200">Los indicadores.</response>
    [HttpGet("resumen")]
    [ProducesResponseType<TablerosDto>(StatusCodes.Status200OK)]
    public async Task<TablerosDto> Resumen(DateOnly? desde, DateOnly? hasta, int? areaId, CancellationToken ct)
    {
        var hoy = DateOnly.FromDateTime(DateTime.Today);
        var (inicio, fin) = new FiltroTableros { Desde = desde, Hasta = hasta, Area = areaId }.Rango(hoy);
        var v = await indicadores.CalcularAsync(inicio, fin, areaId, hoy, ct);
        var t = v.Tarjetas;

        // Por dia: la etiqueta va como fecha ISO (la de la pantalla es "dd/MM", para mostrarse).
        var porDia = v.PorDia.Select((p, i) => new PorcentajeDto(inicio.AddDays(i).ToString("yyyy-MM-dd"), p.Total, p.Cumplen, Redondear(p.Valor))).ToList();

        return new TablerosDto(inicio, fin,
            areaId is { } a && v.NombreArea is { } nombre ? new AreaDto(a, nombre) : null,
            v.TotalVerificaciones, v.TotalIncumplimientos,
            new TarjetasDto(t.Dia, t.EsHoy, t.Verificaciones, t.Cumplen, Redondear(t.Porcentaje), t.Activos, t.SinVerificar, t.SinCumplir),
            porDia,
            v.PorArea.Select(p => new PorcentajeDto(p.Etiqueta, p.Total, p.Cumplen, Redondear(p.Valor))).ToList(),
            v.PorHora.Select(p => new PorcentajeDto(p.Etiqueta, p.Total, p.Cumplen, Redondear(p.Valor))).ToList(),
            v.Faltas.Select(f => new FaltaDto(f.Etiqueta, f.Valor, Math.Round(f.Porcentaje, 1))).ToList(),
            v.Empleados.Select(e => new EmpleadoTableroDto(e.Numero, e.Nombre, e.Area, e.Total, e.Cumplen,
                Redondear(e.Porcentaje), e.DiasConIncidencia)).ToList());
    }

    private static double? Redondear(double? valor) => valor is { } x ? Math.Round(x, 1) : null;
}
