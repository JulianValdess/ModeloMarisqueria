using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using PanelHigiene.Datos;
using PanelHigiene.Htmx;
using PanelHigiene.Modelos;
using PanelHigiene.Servicios;

namespace PanelHigiene.Pages.Registros;

public record PrendaDetalle(ClasePrenda Clase, bool Obligatoria, bool Detectado, decimal? Confianza, string? Caja);

public record VistaDetalle(int Id, DateTime FechaHora, string NumeroEmpleado, string Empleado, string Puesto, string Area,
    bool Cumple, decimal Umbral, string VersionModelo, string Dispositivo, int CuadrosEvaluados, bool TieneImagen,
    IReadOnlyList<PrendaDetalle> Prendas)
{
    public IEnumerable<ClasePrenda> Faltaron => Prendas.Where(p => p.Obligatoria && !p.Detectado).Select(p => p.Clase);
}

/// <summary>
/// Detalle de una verificacion: imagen anotada en grande, confianza por prenda y umbral.
/// Con htmx se abre dentro de la lista (parcial _Detalle); sin JavaScript es una pagina normal.
/// </summary>
public class DetalleModel(ContextoHigiene bd, AlmacenEvidencias evidencias) : PaginaHtmx
{
    public VistaDetalle Vista { get; private set; } = null!;

    public async Task<IActionResult> OnGetAsync(int id, CancellationToken ct)
    {
        var v = await bd.Verificaciones.AsNoTracking()
            .Where(x => x.Id == id)
            .Select(x => new
            {
                x.Id, x.FechaHora, x.Empleado!.NumeroEmpleado, Empleado = x.Empleado.Nombre, x.Empleado.Puesto,
                Area = x.Empleado.Area!.Nombre, x.Cumple, x.UmbralUsado, x.VersionModelo, x.Dispositivo,
                x.CuadrosEvaluados, x.RutaImagenAnotada,
                Prendas = x.Detalles.Select(d => new PrendaDetalle(d.Clase, d.Obligatoria, d.Detectado, d.Confianza, d.CoordenadasCaja)).ToList(),
            })
            .FirstOrDefaultAsync(ct);
        if (v is null)
            return NotFound();

        Vista = new VistaDetalle(v.Id, v.FechaHora, v.NumeroEmpleado, v.Empleado, v.Puesto, v.Area, v.Cumple,
            v.UmbralUsado, v.VersionModelo, v.Dispositivo, v.CuadrosEvaluados,
            evidencias.RutaCompleta(v.RutaImagenAnotada) is not null,
            v.Prendas.OrderBy(p => p.Clase).ToList());

        return ParcialOPagina("_Detalle", Vista);
    }

    /// <summary>La imagen anotada. Vive fuera de wwwroot, asi que solo sale por aqui.</summary>
    public async Task<IActionResult> OnGetImagenAsync(int id, CancellationToken ct)
    {
        var relativa = await bd.Verificaciones.Where(v => v.Id == id).Select(v => v.RutaImagenAnotada).FirstOrDefaultAsync(ct);
        var ruta = evidencias.RutaCompleta(relativa);
        if (ruta is null)
            return NotFound();

        Response.Headers.CacheControl = "private, max-age=3600"; // no se guarda en caches compartidos
        return PhysicalFile(ruta, "image/jpeg");
    }
}
