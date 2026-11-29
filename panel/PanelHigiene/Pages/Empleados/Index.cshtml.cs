using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using PanelHigiene.Datos;
using PanelHigiene.Htmx;
using PanelHigiene.Modelos;

namespace PanelHigiene.Pages.Empleados;

/// <summary>
/// Ejemplo de la convencion de htmx: buscador de empleados que se actualiza solo y
/// boton para activar o desactivar a un empleado. Funciona igual sin JavaScript.
/// </summary>
public class IndexModel(ContextoHigiene bd) : PaginaHtmx
{
    /// <summary>Texto a buscar: numero de empleado (empieza con) o nombre (contiene).</summary>
    [BindProperty(SupportsGet = true)]
    public string? Buscar { get; set; }

    public List<Empleado> Empleados { get; private set; } = [];

    public async Task<IActionResult> OnGetAsync()
    {
        Empleados = await ConsultarEmpleadosAsync();
        return ParcialOPagina("_TablaEmpleados", Empleados);
    }

    public async Task<IActionResult> OnPostCambiarActivoAsync(int id)
    {
        var empleado = await bd.Empleados.Include(e => e.Area).FirstOrDefaultAsync(e => e.Id == id);
        if (empleado is null)
            return NotFound();

        empleado.Activo = !empleado.Activo;
        await bd.SaveChangesAsync();

        // htmx: solo se reemplaza el renglon. Sin JavaScript: se regresa a la lista (con su busqueda).
        if (EsHtmx)
            return Partial("_FilaEmpleado", empleado);
        return RedirectToPage(new { buscar = Buscar });
    }

    private async Task<List<Empleado>> ConsultarEmpleadosAsync()
    {
        var consulta = bd.Empleados.Include(e => e.Area).AsNoTracking();

        var texto = Buscar?.Trim();
        if (!string.IsNullOrEmpty(texto))
            consulta = consulta.Where(e => e.NumeroEmpleado.StartsWith(texto) || e.Nombre.Contains(texto));

        return await consulta.OrderBy(e => e.NumeroEmpleado).ToListAsync();
    }
}
