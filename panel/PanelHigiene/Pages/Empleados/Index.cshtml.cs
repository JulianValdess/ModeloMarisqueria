using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using PanelHigiene.Datos;
using PanelHigiene.Htmx;
using PanelHigiene.Modelos;

namespace PanelHigiene.Pages.Empleados;

/// <summary>
/// Catalogo de empleados: busqueda que se actualiza sola, alta y edicion (pagina Editar) y baja
/// logica (campo Activo; nunca se borra, porque sus verificaciones lo necesitan). Es tambien el
/// ejemplo de referencia de la convencion de htmx (ver CLAUDE.md). Funciona sin JavaScript.
/// </summary>
public class IndexModel(ContextoHigiene bd) : PaginaHtmx
{
    /// <summary>Texto a buscar: numero de empleado (empieza con) o nombre (contiene).</summary>
    [BindProperty(SupportsGet = true)]
    public string? Buscar { get; set; }

    /// <summary>"activos", "bajas" o vacio (todos).</summary>
    [BindProperty(SupportsGet = true)]
    public string? Estado { get; set; }

    public List<Empleado> Empleados { get; private set; } = [];

    public async Task<IActionResult> OnGetAsync()
    {
        Empleados = await ConsultarEmpleadosAsync();
        return ParcialOPagina("_TablaEmpleados", Empleados);
    }

    /// <summary>Baja logica o reactivacion. El empleado dado de baja no puede verificarse.</summary>
    public async Task<IActionResult> OnPostCambiarActivoAsync(int id)
    {
        var empleado = await bd.Empleados.Include(e => e.Area).FirstOrDefaultAsync(e => e.Id == id);
        if (empleado is null)
            return NotFound();

        empleado.Activo = !empleado.Activo;
        await bd.SaveChangesAsync();

        // htmx: solo se reemplaza el renglon. Sin JavaScript: se regresa a la lista (con sus filtros).
        if (EsHtmx)
            return Partial("_FilaEmpleado", empleado);
        TempData["Aviso"] = empleado.Activo ? $"Se reactivó a {empleado.Nombre}." : $"Se dio de baja a {empleado.Nombre}.";
        return RedirectToPage(new { buscar = Buscar, estado = Estado });
    }

    private async Task<List<Empleado>> ConsultarEmpleadosAsync()
    {
        var consulta = bd.Empleados.Include(e => e.Area).AsNoTracking();

        var texto = Buscar?.Trim();
        if (!string.IsNullOrEmpty(texto))
            consulta = consulta.Where(e => e.NumeroEmpleado.StartsWith(texto) || e.Nombre.Contains(texto));

        if (Estado == "activos")
            consulta = consulta.Where(e => e.Activo);
        else if (Estado == "bajas")
            consulta = consulta.Where(e => !e.Activo);

        return await consulta.OrderBy(e => e.NumeroEmpleado).ToListAsync();
    }
}
