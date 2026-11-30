using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.EntityFrameworkCore;
using PanelHigiene.Datos;
using PanelHigiene.Modelos;

namespace PanelHigiene.Pages.Areas;

public class AreaFormulario
{
    [Display(Name = "Nombre del área")]
    [Required(ErrorMessage = "Escriba el nombre del área.")]
    [StringLength(100, ErrorMessage = "El nombre es demasiado largo (máximo 100 letras).")]
    public string? Nombre { get; set; } = "";

    [Display(Name = "Activa")]
    public bool Activa { get; set; } = true;

    /// <summary>Prendas obligatorias marcadas ("gorra", "cubrebocas", "mandil").</summary>
    public List<string> Obligatorias { get; set; } = [];
}

/// <summary>Alta (/Areas/Editar) y edicion (/Areas/Editar/1) de un area con sus requisitos.</summary>
public class EditarModel(ContextoHigiene bd) : PageModel
{
    [BindProperty]
    public AreaFormulario Formulario { get; set; } = new();

    public int? Id { get; private set; }
    public int EmpleadosActivos { get; private set; }
    public bool EsNuevo => Id is null;

    public async Task<IActionResult> OnGetAsync(int? id, CancellationToken ct)
    {
        if (id is null)
        {
            // Un area nueva arranca exigiendo las tres prendas; se quitan las que no apliquen.
            Formulario.Obligatorias = Enum.GetNames<ClasePrenda>().ToList();
            return Page();
        }

        var area = await bd.Areas.AsNoTracking().Include(a => a.Requisitos).FirstOrDefaultAsync(a => a.Id == id, ct);
        if (area is null)
            return NotFound();

        Id = area.Id;
        EmpleadosActivos = await bd.Empleados.CountAsync(e => e.AreaId == area.Id && e.Activo, ct);
        Formulario = new AreaFormulario
        {
            Nombre = area.Nombre,
            Activa = area.Activa,
            Obligatorias = area.PrendasObligatorias.Select(p => p.ToString()).ToList(),
        };
        return Page();
    }

    public async Task<IActionResult> OnPostAsync(int? id, CancellationToken ct)
    {
        Id = id;
        var area = id is null ? new Area() : await bd.Areas.Include(a => a.Requisitos).FirstOrDefaultAsync(a => a.Id == id, ct);
        if (area is null)
            return NotFound();

        var nombre = Formulario.Nombre?.Trim() ?? ""; // un campo vacio llega como null
        var prendas = (Formulario.Obligatorias ?? [])
            .Select(o => Enum.TryParse<ClasePrenda>(o, out var c) && Enum.IsDefined(c) ? c : (ClasePrenda?)null)
            .OfType<ClasePrenda>().Distinct().ToList();
        if (id is not null)
            EmpleadosActivos = await bd.Empleados.CountAsync(e => e.AreaId == area.Id && e.Activo, ct);

        // Un area no puede quedarse sin ninguna prenda obligatoria.
        if (prendas.Count == 0)
            ModelState.AddModelError("Formulario.Obligatorias", Area.ErrorSinPrendas);

        // El nombre no se repite (la comparacion de SQL Server no distingue mayusculas).
        if (ModelState.IsValid && await bd.Areas.AnyAsync(a => a.Nombre == nombre && a.Id != area.Id, ct))
            ModelState.AddModelError("Formulario.Nombre", $"Ya existe un área llamada «{nombre}».");

        // No se desactiva un area que todavia tiene gente: se quedarian sin a quien pertenecer.
        if (!Formulario.Activa && area.Activa && EmpleadosActivos > 0)
            ModelState.AddModelError("Formulario.Activa",
                $"No se puede desactivar: tiene {EmpleadosActivos} empleado(s) activo(s). Cámbielos de área o déles de baja primero.");

        if (!ModelState.IsValid)
            return Page();

        area.Nombre = nombre;
        area.Activa = Formulario.Activa;
        area.FijarRequisitos(prendas);
        if (id is null)
            bd.Areas.Add(area);

        try
        {
            await bd.SaveChangesAsync(ct);
        }
        catch (DbUpdateException)
        {
            ModelState.AddModelError("Formulario.Nombre", $"Ya existe un área llamada «{nombre}».");
            return Page();
        }

        TempData["Aviso"] = id is null
            ? $"Se dio de alta el área {nombre}, que exige {string.Join(", ", area.PrendasObligatorias)}."
            : $"Se guardaron los cambios del área {nombre}.";
        return RedirectToPage("Index");
    }
}
