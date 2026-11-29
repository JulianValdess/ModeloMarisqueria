using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace PanelHigiene.Htmx;

/// <summary>
/// Base de las paginas que usan htmx. Convencion del proyecto:
/// si la peticion viene de htmx se devuelve solo la vista parcial (_Algo.cshtml);
/// si no (primera carga, recarga, JavaScript deshabilitado), la pagina completa.
/// </summary>
public abstract class PaginaHtmx : PageModel
{
    /// <summary>Verdadero si la peticion la hizo htmx.</summary>
    public bool EsHtmx => Request.EsHtmx();

    /// <summary>
    /// Devuelve la parcial si la peticion es de htmx, o la pagina completa si no.
    /// La pagina completa debe pintar esa misma parcial por dentro, para que el HTML sea igual.
    /// </summary>
    protected IActionResult ParcialOPagina(string parcial, object? modelo)
    {
        // La misma URL responde distinto segun el encabezado: el navegador no debe mezclarlas en cache.
        Response.Headers.Append("Vary", "HX-Request");
        return EsHtmx ? Partial(parcial, modelo) : Page();
    }
}

public static class ExtensionesHtmx
{
    /// <summary>
    /// htmx manda el encabezado HX-Request: true en cada peticion que hace.
    /// Excepcion: al volver con el boton Atras, htmx puede pedir la pagina para restaurar el
    /// historial (HX-History-Restore-Request: true) y en ese caso necesita la pagina completa.
    /// </summary>
    public static bool EsHtmx(this HttpRequest peticion) =>
        peticion.Headers["HX-Request"] == "true"
        && peticion.Headers["HX-History-Restore-Request"] != "true";
}
