using PanelHigiene.Modelos;

namespace PanelHigiene.Pages.Registros;

/// <summary>
/// Filtros de la pantalla de Registros. Viajan en la URL (?desde=2026-11-01&amp;area=1...) para que
/// la tabla, la paginacion y el CSV usen exactamente los mismos.
/// </summary>
public class FiltroRegistros
{
    public DateOnly? Desde { get; set; }
    public DateOnly? Hasta { get; set; }

    /// <summary>Numero de empleado (empieza con) o parte del nombre.</summary>
    public string? Empleado { get; set; }

    /// <summary>Id del area.</summary>
    public int? Area { get; set; }

    /// <summary>"cumple", "no-cumple" o vacio (todos).</summary>
    public string? Resultado { get; set; }

    public bool HayFiltros =>
        Desde is not null || Hasta is not null || !string.IsNullOrWhiteSpace(Empleado) || Area is not null ||
        Resultado is "cumple" or "no-cumple";

    public IQueryable<Verificacion> Aplicar(IQueryable<Verificacion> consulta)
    {
        // Si las fechas vienen al reves, se acomodan en lugar de dar una tabla vacia.
        var (desde, hasta) = Desde > Hasta ? (Hasta, Desde) : (Desde, Hasta);

        if (desde is { } d)
            consulta = consulta.Where(v => v.FechaHora >= d.ToDateTime(TimeOnly.MinValue));
        if (hasta is { } h)
            consulta = consulta.Where(v => v.FechaHora < h.AddDays(1).ToDateTime(TimeOnly.MinValue)); // incluye todo ese dia

        var texto = Empleado?.Trim();
        if (!string.IsNullOrEmpty(texto))
            consulta = consulta.Where(v => v.Empleado!.NumeroEmpleado.StartsWith(texto) || v.Empleado.Nombre.Contains(texto));

        if (Area is { } area)
            consulta = consulta.Where(v => v.Empleado!.AreaId == area);

        if (Resultado == "cumple")
            consulta = consulta.Where(v => v.Cumple);
        else if (Resultado == "no-cumple")
            consulta = consulta.Where(v => !v.Cumple);

        return consulta;
    }

    /// <summary>Los filtros como valores de ruta, para armar enlaces (paginas y CSV).</summary>
    public Dictionary<string, object?> ComoRuta(int? pagina = null, string? handler = null) => new()
    {
        ["desde"] = Desde?.ToString("yyyy-MM-dd"),
        ["hasta"] = Hasta?.ToString("yyyy-MM-dd"),
        ["empleado"] = string.IsNullOrWhiteSpace(Empleado) ? null : Empleado.Trim(),
        ["area"] = Area,
        ["resultado"] = Resultado is "cumple" or "no-cumple" ? Resultado : null,
        ["pagina"] = pagina is > 1 ? pagina : null,
        ["handler"] = handler,
    };
}
