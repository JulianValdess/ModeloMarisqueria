using Microsoft.AspNetCore.Html;
using Microsoft.AspNetCore.Mvc.Rendering;

namespace PanelHigiene.Vistas;

/// <summary>
/// Dibuja un icono de Lucide desde el sprite local (wwwroot/lib/lucide/iconos.svg).
/// Uso en una vista: @Html.Icono("camera")
/// Para agregar un icono, hay que sumarlo al sprite (ver wwwroot/lib/LEEME.md).
/// </summary>
public static class Iconos
{
    public static IHtmlContent Icono(this IHtmlHelper html, string nombre, string clase = "icono") =>
        new HtmlString(
            $"<svg class=\"{clase}\" aria-hidden=\"true\" focusable=\"false\">" +
            $"<use href=\"/lib/lucide/iconos.svg#{nombre}\"></use></svg>");
}
