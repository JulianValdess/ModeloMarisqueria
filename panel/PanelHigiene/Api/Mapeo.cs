using PanelHigiene.Modelos;

namespace PanelHigiene.Api;

/// <summary>De entidades a los contratos de la API (mapeo a mano, sin librerias).</summary>
public static class Mapeo
{
    public static string UrlImagen(int idVerificacion) => $"/api/verificaciones/{idVerificacion}/imagen";

    /// <param name="e">Con Area y Area.Requisitos cargados.</param>
    public static EmpleadoDto Empleado(Empleado e) => new(
        e.NumeroEmpleado, e.Nombre, e.Puesto, e.Activo,
        new AreaDto(e.AreaId, e.Area!.Nombre),
        e.Area.PrendasObligatorias.Select(p => p.ToString()).ToList());

    /// <param name="v">Con Detalles cargados.</param>
    public static VerificacionDto Verificacion(Verificacion v) => new(
        v.Id, v.FechaHora, v.Cumple,
        v.Detalles.Where(d => d.Obligatoria && !d.Detectado).Select(d => d.Clase).Order().Select(c => c.ToString()).ToList(),
        v.Detalles.OrderBy(d => d.Clase).Select(d => new PrendaDto(d.Clase.ToString(), d.Obligatoria, d.Detectado, d.Confianza)).ToList(),
        v.UmbralUsado, v.VersionModelo, v.Dispositivo, UrlImagen(v.Id));
}
