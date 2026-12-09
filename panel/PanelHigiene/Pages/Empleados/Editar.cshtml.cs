using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.AspNetCore.Mvc.Rendering;
using Microsoft.EntityFrameworkCore;
using PanelHigiene.Datos;
using PanelHigiene.Modelos;

namespace PanelHigiene.Pages.Empleados;

/// <summary>Lo que se captura de un empleado.</summary>
public class EmpleadoFormulario
{
    [Display(Name = "Número de empleado")]
    [Required(ErrorMessage = "Escriba el número de empleado.")]
    [RegularExpression(@"^\s*\d{1,10}\s*$", ErrorMessage = "El número lleva solo dígitos, hasta 10.")]
    public string? NumeroEmpleado { get; set; } = "";

    [Display(Name = "Nombre completo")]
    [Required(ErrorMessage = "Escriba el nombre.")]
    [StringLength(150, ErrorMessage = "El nombre es demasiado largo (máximo 150 letras).")]
    public string? Nombre { get; set; } = "";

    [Display(Name = "Puesto")]
    [Required(ErrorMessage = "Escriba el puesto.")]
    [StringLength(100, ErrorMessage = "El puesto es demasiado largo (máximo 100 letras).")]
    public string? Puesto { get; set; } = "";

    [Display(Name = "Área")]
    [Required(ErrorMessage = "Elija el área.")]
    public int? AreaId { get; set; }

    [Display(Name = "Es supervisor")]
    public bool EsSupervisor { get; set; }
}

/// <summary>Alta (/Empleados/Editar) y edicion (/Empleados/Editar/5) de un empleado.</summary>
public class EditarModel(ContextoHigiene bd) : PageModel
{
    [BindProperty]
    public EmpleadoFormulario Formulario { get; set; } = new();

    public int? Id { get; private set; }
    public bool Activo { get; private set; } = true;
    public List<SelectListItem> Areas { get; private set; } = [];
    public bool EsNuevo => Id is null;

    public async Task<IActionResult> OnGetAsync(int? id, CancellationToken ct)
    {
        if (id is not null)
        {
            var e = await bd.Empleados.AsNoTracking().FirstOrDefaultAsync(x => x.Id == id, ct);
            if (e is null)
                return NotFound();
            Id = e.Id;
            Activo = e.Activo;
            Formulario = new EmpleadoFormulario
            {
                NumeroEmpleado = e.NumeroEmpleado, Nombre = e.Nombre, Puesto = e.Puesto, AreaId = e.AreaId,
                EsSupervisor = e.EsSupervisor,
            };
        }
        await CargarAreasAsync(ct);
        return Page();
    }

    public async Task<IActionResult> OnPostAsync(int? id, CancellationToken ct)
    {
        Id = id;
        var empleado = id is null ? new Empleado { FechaAlta = DateTime.Today } : await bd.Empleados.FirstOrDefaultAsync(x => x.Id == id, ct);
        if (empleado is null)
            return NotFound();
        Activo = empleado.Activo;

        // Un campo vacio llega como null: se normaliza antes de usarlo.
        var numero = Formulario.NumeroEmpleado?.Trim() ?? "";
        var nombre = Formulario.Nombre?.Trim() ?? "";
        var puesto = Formulario.Puesto?.Trim() ?? "";

        if (ModelState.IsValid)
        {
            // El numero no se puede repetir: es con lo que el empleado se identifica.
            var dueno = await bd.Empleados.AsNoTracking()
                .Where(e => e.NumeroEmpleado == numero && e.Id != empleado.Id)
                .Select(e => e.Nombre).FirstOrDefaultAsync(ct);
            if (dueno is not null)
                ModelState.AddModelError("Formulario.NumeroEmpleado", $"El número {numero} ya es de {dueno}.");

            // El area debe existir y estar activa (salvo que sea la que ya tenia).
            var area = await bd.Areas.AsNoTracking().FirstOrDefaultAsync(a => a.Id == Formulario.AreaId, ct);
            if (area is null || (!area.Activa && area.Id != empleado.AreaId))
                ModelState.AddModelError("Formulario.AreaId", "Elija un área activa.");
        }

        if (!ModelState.IsValid)
        {
            await CargarAreasAsync(ct);
            return Page();
        }

        empleado.NumeroEmpleado = numero;
        empleado.Nombre = nombre;
        empleado.Puesto = puesto;
        empleado.AreaId = Formulario.AreaId!.Value;
        empleado.EsSupervisor = Formulario.EsSupervisor;
        if (id is null)
            bd.Empleados.Add(empleado);

        try
        {
            await bd.SaveChangesAsync(ct);
        }
        catch (DbUpdateException)
        {
            // Dos personas guardaron el mismo numero casi al mismo tiempo: lo detiene el indice unico.
            ModelState.AddModelError("Formulario.NumeroEmpleado", $"El número {numero} ya está registrado.");
            await CargarAreasAsync(ct);
            return Page();
        }

        TempData["Aviso"] = id is null ? $"Se dio de alta a {nombre} con el número {numero}." : $"Se guardaron los cambios de {nombre}.";
        return RedirectToPage("Index");
    }

    private async Task CargarAreasAsync(CancellationToken ct)
    {
        // Solo areas activas, mas la actual del empleado aunque se haya desactivado.
        var actual = Formulario.AreaId;
        Areas = await bd.Areas.AsNoTracking()
            .Where(a => a.Activa || a.Id == actual)
            .OrderBy(a => a.Nombre)
            .Select(a => new SelectListItem(a.Activa ? a.Nombre : a.Nombre + " (inactiva)", a.Id.ToString()))
            .ToListAsync(ct);
    }
}
