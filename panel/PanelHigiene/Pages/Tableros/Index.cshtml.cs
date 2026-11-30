using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Rendering;
using Microsoft.EntityFrameworkCore;
using PanelHigiene.Datos;
using PanelHigiene.Htmx;
using PanelHigiene.Servicios;

namespace PanelHigiene.Pages.Tableros;

/// <summary>
/// Tableros de cumplimiento. Los calculos viven en IndicadoresTableros (los comparte con la API
/// /api/tableros/resumen, asi los dos dan los mismos numeros).
/// </summary>
public class IndexModel(ContextoHigiene bd, IndicadoresTableros indicadores) : PaginaHtmx
{
    public VistaTableros Vista { get; private set; } = null!;
    public DateOnly Hoy { get; private set; }
    public List<SelectListItem> Areas { get; private set; } = [];

    public async Task<IActionResult> OnGetAsync([FromQuery] FiltroTableros filtro, CancellationToken ct)
    {
        var hoy = DateOnly.FromDateTime(DateTime.Today);
        var (desde, hasta) = filtro.Rango(hoy);
        Hoy = hoy;
        Vista = await indicadores.CalcularAsync(desde, hasta, filtro.Area, hoy, ct);

        // Los filtros estan dentro de la parcial (un atajo como "7 dias" cambia las fechas que se
        // ven en los campos), asi que las areas se cargan tambien en las peticiones de htmx.
        Areas = (await bd.Areas.AsNoTracking().OrderBy(a => a.Nombre).ToListAsync(ct))
            .Select(a => new SelectListItem(a.Nombre, a.Id.ToString(), a.Id == filtro.Area)).ToList();

        return ParcialOPagina("_Tableros", this);
    }
}
