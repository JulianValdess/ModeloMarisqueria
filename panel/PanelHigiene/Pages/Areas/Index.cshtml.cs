using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using PanelHigiene.Datos;
using PanelHigiene.Htmx;
using PanelHigiene.Modelos;

namespace PanelHigiene.Pages.Areas;

/// <summary>Un renglon de la lista de areas.</summary>
public record FilaArea(int Id, string Nombre, bool Activa, int EmpleadosActivos, IReadOnlySet<ClasePrenda> Obligatorias)
{
    /// <summary>Mensaje de error del ultimo cambio (p. ej. quitar la ultima prenda).</summary>
    public string? Error { get; init; }

    /// <summary>Verdadero justo despues de guardar, para confirmarlo en el renglon.</summary>
    public bool Guardado { get; init; }
}

/// <summary>
/// Lista de areas con sus requisitos. Las casillas de prendas se guardan al cambiarlas (htmx);
/// sin JavaScript, con el boton Guardar de cada renglon. Alta y edicion del nombre: pagina Editar.
/// </summary>
public class IndexModel(ContextoHigiene bd) : PaginaHtmx
{
    public List<FilaArea> Areas { get; private set; } = [];

    public async Task OnGetAsync(CancellationToken ct)
    {
        Areas = await bd.Areas.AsNoTracking()
            .OrderBy(a => a.Nombre)
            .Select(a => new FilaArea(a.Id, a.Nombre, a.Activa,
                a.Empleados.Count(e => e.Activo),
                a.Requisitos.Where(r => r.Obligatorio).Select(r => r.Clase).ToHashSet()))
            .ToListAsync(ct);
    }

    /// <summary>Guarda que prendas exige el area. Debe quedar al menos una.</summary>
    public async Task<IActionResult> OnPostRequisitosAsync(int id, List<string> obligatorias, CancellationToken ct)
    {
        var area = await bd.Areas.Include(a => a.Requisitos).FirstOrDefaultAsync(a => a.Id == id, ct);
        if (area is null)
            return NotFound();

        var prendas = obligatorias
            .Select(o => Enum.TryParse<ClasePrenda>(o, out var c) && Enum.IsDefined(c) ? c : (ClasePrenda?)null)
            .OfType<ClasePrenda>()
            .Distinct()
            .ToList();

        if (prendas.Count == 0)
        {
            // No se guarda nada: el renglon vuelve a mostrar lo que hay en la base, con el error.
            if (EsHtmx)
                return Partial("_FilaArea", await FilaAsync(id, ct) with { Error = Area.ErrorSinPrendas });
            TempData["Error"] = $"{area.Nombre}: {Area.ErrorSinPrendas} No se guardó el cambio.";
            return RedirectToPage();
        }

        area.FijarRequisitos(prendas);
        await bd.SaveChangesAsync(ct);

        if (EsHtmx)
            return Partial("_FilaArea", await FilaAsync(id, ct) with { Guardado = true });
        TempData["Aviso"] = $"Se guardó lo que exige {area.Nombre}: {string.Join(", ", area.PrendasObligatorias)}.";
        return RedirectToPage();
    }

    private Task<FilaArea> FilaAsync(int id, CancellationToken ct) =>
        bd.Areas.AsNoTracking().Where(a => a.Id == id)
            .Select(a => new FilaArea(a.Id, a.Nombre, a.Activa,
                a.Empleados.Count(e => e.Activo),
                a.Requisitos.Where(r => r.Obligatorio).Select(r => r.Clase).ToHashSet()))
            .FirstAsync(ct);
}
