using System.Globalization;
using Microsoft.EntityFrameworkCore;
using PanelHigiene.Datos;
using PanelHigiene.Modelos;
using PanelHigiene.Vistas;

namespace PanelHigiene.Servicios;

/// <summary>Rango de fechas y area. Sin fechas: los ultimos 30 dias.</summary>
public class FiltroTableros
{
    public const int DiasPorOmision = 30;
    public const int DiasMaximos = 366;

    public DateOnly? Desde { get; set; }
    public DateOnly? Hasta { get; set; }
    public int? Area { get; set; }

    /// <summary>Completa y acomoda el rango: fechas al reves se voltean y no pasa de un ano.</summary>
    public (DateOnly Desde, DateOnly Hasta) Rango(DateOnly hoy)
    {
        var hasta = Hasta ?? hoy;
        var desde = Desde ?? hasta.AddDays(-(DiasPorOmision - 1));
        if (desde > hasta)
            (desde, hasta) = (hasta, desde);
        if (hasta.DayNumber - desde.DayNumber >= DiasMaximos)
            desde = hasta.AddDays(-(DiasMaximos - 1));
        return (desde, hasta);
    }
}

/// <summary>Como va un empleado activo en el chequeo de un dia.</summary>
public enum EstadoChequeo
{
    /// <summary>Tiene al menos una verificacion que cumplio.</summary>
    Paso,
    /// <summary>Se verifico, pero ninguna verificacion cumplio todavia.</summary>
    NoHaCumplido,
    /// <summary>No se ha verificado.</summary>
    SinVerificar,
}

/// <summary>Un empleado activo y su chequeo del dia.</summary>
public record ChequeoEmpleado(string Numero, string Nombre, string Area, EstadoChequeo Estado,
    int Verificaciones, DateTime? HoraQuePaso, DateTime? UltimaVerificacion, IReadOnlyList<ClasePrenda> FaltaronEnLaUltima);

/// <summary>Tarjetas de arriba: el dia es hoy si esta en el rango; si no, el ultimo dia del rango.</summary>
public record Tarjetas(DateOnly Dia, bool EsHoy, int Verificaciones, int Cumplen, int Activos, int SinVerificar, int SinCumplir)
{
    public double? Porcentaje => Verificaciones == 0 ? null : 100.0 * Cumplen / Verificaciones;
    public int Pendientes => SinVerificar + SinCumplir;
}

/// <summary>Un dia de un empleado. Incidencia = al menos una verificacion de ese dia no cumplio.</summary>
public record DiaEmpleado(int Total, int Cumplen)
{
    public bool Incidencia => Cumplen < Total;
}

/// <summary>Un renglon de "cumplimiento por empleado".</summary>
public record FilaEmpleado(string Numero, string Nombre, string Area, int Total, int Cumplen,
    IReadOnlyDictionary<DateOnly, DiaEmpleado> Dias)
{
    public double? Porcentaje => Total == 0 ? null : 100.0 * Cumplen / Total;
    public IReadOnlyList<DateOnly> DiasConIncidencia => Dias.Where(d => d.Value.Incidencia).Select(d => d.Key).Order().ToList();
}

public record VistaTableros(
    DateOnly Desde, DateOnly Hasta, int? Area, string? NombreArea,
    Tarjetas Tarjetas,
    int TotalVerificaciones, int TotalIncumplimientos,
    IReadOnlyList<PuntoPorcentaje> PorDia,
    IReadOnlyList<PuntoPorcentaje> PorArea,
    IReadOnlyList<BarraRanking> Faltas,
    IReadOnlyList<PuntoPorcentaje> PorHora,
    IReadOnlyList<FilaEmpleado> Empleados)
{
    /// <summary>La tira dia por dia solo cabe en periodos cortos.</summary>
    public const int DiasMaximosTira = 62;
    public int Dias => Hasta.DayNumber - Desde.DayNumber + 1;
    public bool MostrarTira => Dias <= DiasMaximosTira;
}

/// <summary>
/// Indicadores de cumplimiento. Los usan la pantalla de Tableros y la API, asi los dos dan los
/// mismos numeros. Todo respeta el rango de fechas y el area. Las sumas se hacen en SQL
/// (GROUP BY), para que no se haga lento cuando crezca la tabla de verificaciones.
/// </summary>
public class IndicadoresTableros(ContextoHigiene bd)
{
    private static readonly CultureInfo Mx = CultureInfo.GetCultureInfo("es-MX");

    public async Task<VistaTableros> CalcularAsync(DateOnly desde, DateOnly hasta, int? area, DateOnly hoy, CancellationToken ct)
    {
        var inicio = desde.ToDateTime(TimeOnly.MinValue);
        var fin = hasta.AddDays(1).ToDateTime(TimeOnly.MinValue); // incluye todo el ultimo dia

        var enRango = bd.Verificaciones.AsNoTracking().Where(v => v.FechaHora >= inicio && v.FechaHora < fin);
        if (area is { } a)
            enRango = enRango.Where(v => v.Empleado!.AreaId == a);

        // 1. Por dia (todos los dias del rango; los que no tienen datos quedan vacios, no en 0 %).
        var dias = await enRango.GroupBy(v => v.FechaHora.Date)
            .Select(g => new { Dia = g.Key, Total = g.Count(), Cumplen = g.Count(v => v.Cumple) })
            .ToDictionaryAsync(x => DateOnly.FromDateTime(x.Dia), ct);
        var porDia = new List<PuntoPorcentaje>();
        for (var d = desde; d <= hasta; d = d.AddDays(1))
        {
            dias.TryGetValue(d, out var x);
            porDia.Add(Punto(d.ToString("dd/MM", Mx), x?.Total ?? 0, x?.Cumplen ?? 0, d.ToString("dddd d 'de' MMMM", Mx)));
        }

        // 2. Por area.
        var porArea = (await enRango.GroupBy(v => v.Empleado!.Area!.Nombre)
                .Select(g => new { Area = g.Key, Total = g.Count(), Cumplen = g.Count(v => v.Cumple) })
                .ToListAsync(ct))
            .OrderBy(x => x.Area)
            .Select(x => Punto(x.Area, x.Total, x.Cumplen, x.Area))
            .ToList();

        // 3. Que prenda falta mas: detalles que el area exigia y no se detectaron.
        var faltas = await enRango.SelectMany(v => v.Detalles)
            .Where(d => d.Obligatoria && !d.Detectado)
            .GroupBy(d => d.Clase)
            .Select(g => new { Clase = g.Key, Veces = g.Count() })
            .ToDictionaryAsync(x => x.Clase, x => x.Veces, ct);
        var totalIncumplimientos = await enRango.CountAsync(v => !v.Cumple, ct);
        var ranking = Enum.GetValues<ClasePrenda>()
            .Select(c => new BarraRanking(c.ToString(), faltas.GetValueOrDefault(c),
                totalIncumplimientos == 0 ? 0 : 100.0 * faltas.GetValueOrDefault(c) / totalIncumplimientos))
            .OrderByDescending(b => b.Valor).ThenBy(b => b.Etiqueta)
            .ToList();

        // 4. Por hora del dia: de la primera a la ultima hora con datos, sin huecos en el eje.
        var horas = await enRango.GroupBy(v => v.FechaHora.Hour)
            .Select(g => new { Hora = g.Key, Total = g.Count(), Cumplen = g.Count(v => v.Cumple) })
            .ToDictionaryAsync(x => x.Hora, ct);
        var porHora = new List<PuntoPorcentaje>();
        if (horas.Count > 0)
            for (var h = horas.Keys.Min(); h <= horas.Keys.Max(); h++)
            {
                horas.TryGetValue(h, out var x);
                porHora.Add(Punto(h.ToString("00"), x?.Total ?? 0, x?.Cumplen ?? 0, $"de {h:00}:00 a {h:00}:59"));
            }

        var totalVerificaciones = porDia.Sum(p => p.Total);
        var nombreArea = area is null ? null : await bd.Areas.Where(x => x.Id == area).Select(x => x.Nombre).FirstOrDefaultAsync(ct);

        return new VistaTableros(desde, hasta, area, nombreArea,
            await TarjetasAsync(hoy >= desde && hoy <= hasta ? hoy : hasta, hoy, area, ct),
            totalVerificaciones, totalIncumplimientos, porDia, porArea, ranking, porHora,
            await PorEmpleadoAsync(enRango, area, ct));
    }

    /// <summary>
    /// Cada empleado activo (del area) y como va en el chequeo de ese dia: ya paso, se verifico
    /// pero no ha cumplido, o no se ha verificado. No hay turnos en el sistema: son todos los
    /// empleados activos.
    /// </summary>
    public async Task<IReadOnlyList<ChequeoEmpleado>> ChequeoDelDiaAsync(DateOnly dia, int? area, CancellationToken ct)
    {
        var inicio = dia.ToDateTime(TimeOnly.MinValue);
        var fin = dia.AddDays(1).ToDateTime(TimeOnly.MinValue);

        var empleados = bd.Empleados.AsNoTracking().Where(e => e.Activo);
        if (area is { } a)
            empleados = empleados.Where(e => e.AreaId == a);
        var delDia = bd.Verificaciones.AsNoTracking().Where(v => v.FechaHora >= inicio && v.FechaHora < fin);

        var filas = await empleados
            .OrderBy(e => e.Area!.Nombre).ThenBy(e => e.NumeroEmpleado)
            .Select(e => new
            {
                e.NumeroEmpleado,
                e.Nombre,
                Area = e.Area!.Nombre,
                Total = delDia.Count(v => v.EmpleadoId == e.Id),
                HoraQuePaso = delDia.Where(v => v.EmpleadoId == e.Id && v.Cumple).Min(v => (DateTime?)v.FechaHora),
                Ultima = delDia.Where(v => v.EmpleadoId == e.Id).OrderByDescending(v => v.FechaHora)
                    .Select(v => new
                    {
                        v.FechaHora,
                        Faltaron = v.Detalles.Where(d => d.Obligatoria && !d.Detectado).Select(d => d.Clase).ToList(),
                    })
                    .FirstOrDefault(),
            })
            .ToListAsync(ct);

        return filas.Select(f => new ChequeoEmpleado(f.NumeroEmpleado, f.Nombre, f.Area,
                f.HoraQuePaso is not null ? EstadoChequeo.Paso : f.Total > 0 ? EstadoChequeo.NoHaCumplido : EstadoChequeo.SinVerificar,
                f.Total, f.HoraQuePaso, f.Ultima?.FechaHora,
                (f.Ultima?.Faltaron ?? []).Order().ToList()))
            .ToList();
    }

    /// <summary>
    /// 5. Por empleado: su porcentaje y, dia por dia, si tuvo alguna incidencia. Se suma en SQL
    /// por empleado y dia. Aparecen todos los activos (del area), aunque no se hayan verificado,
    /// y los inactivos que si tuvieron verificaciones en el periodo.
    /// Orden: del menor al mayor cumplimiento (lo que hay que atender, primero).
    /// </summary>
    private async Task<IReadOnlyList<FilaEmpleado>> PorEmpleadoAsync(IQueryable<Verificacion> enRango, int? area, CancellationToken ct)
    {
        var porDia = await enRango.GroupBy(v => new { v.EmpleadoId, Dia = v.FechaHora.Date })
            .Select(g => new { g.Key.EmpleadoId, g.Key.Dia, Total = g.Count(), Cumplen = g.Count(v => v.Cumple) })
            .ToListAsync(ct);
        var conDatos = porDia.Select(x => x.EmpleadoId).Distinct().ToList();

        var empleados = await bd.Empleados.AsNoTracking()
            .Where(e => (e.Activo && (area == null || e.AreaId == area)) || conDatos.Contains(e.Id))
            .Select(e => new { e.Id, e.NumeroEmpleado, e.Nombre, Area = e.Area!.Nombre })
            .ToListAsync(ct);

        return empleados
            .Select(e =>
            {
                var dias = porDia.Where(x => x.EmpleadoId == e.Id)
                    .ToDictionary(x => DateOnly.FromDateTime(x.Dia), x => new DiaEmpleado(x.Total, x.Cumplen));
                return new FilaEmpleado(e.NumeroEmpleado, e.Nombre, e.Area,
                    dias.Values.Sum(d => d.Total), dias.Values.Sum(d => d.Cumplen), dias);
            })
            .OrderBy(f => f.Total == 0)                 // los que no se verificaron, al final
            .ThenBy(f => f.Porcentaje)
            .ThenByDescending(f => f.DiasConIncidencia.Count)
            .ThenBy(f => f.Nombre)
            .ToList();
    }

    /// <summary>Verificaciones y cumplimiento del dia, y cuantos empleados no han pasado el chequeo.</summary>
    private async Task<Tarjetas> TarjetasAsync(DateOnly dia, DateOnly hoy, int? area, CancellationToken ct)
    {
        var inicio = dia.ToDateTime(TimeOnly.MinValue);
        var fin = dia.AddDays(1).ToDateTime(TimeOnly.MinValue);

        var delDia = bd.Verificaciones.AsNoTracking().Where(v => v.FechaHora >= inicio && v.FechaHora < fin);
        if (area is { } a)
            delDia = delDia.Where(v => v.Empleado!.AreaId == a);

        var verificaciones = await delDia.CountAsync(ct);
        var cumplen = await delDia.CountAsync(v => v.Cumple, ct);
        var chequeo = await ChequeoDelDiaAsync(dia, area, ct);

        return new Tarjetas(dia, dia == hoy, verificaciones, cumplen, chequeo.Count,
            SinVerificar: chequeo.Count(e => e.Estado == EstadoChequeo.SinVerificar),
            SinCumplir: chequeo.Count(e => e.Estado == EstadoChequeo.NoHaCumplido));
    }

    private static PuntoPorcentaje Punto(string etiqueta, int total, int cumplen, string descripcion) =>
        new(etiqueta, total == 0 ? null : 100.0 * cumplen / total, total, cumplen, descripcion);
}
