using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using PanelHigiene.Datos;
using PanelHigiene.Modelos;
using PanelHigiene.Servicios;

namespace PanelHigiene.Pages.Estacion;

/// <summary>
/// Estacion de verificacion. El flujo de captura (teclado, camara, rafaga, voz) es JavaScript
/// (wwwroot/js/estacion.js); aqui solo estan los pasos que tocan la base y el servicio:
///   GET  ?handler=Empleado&amp;numero=1001   busca al empleado y lo que exige su area
///   POST ?handler=Encuadre                  pregunta si la persona esta dentro de la silueta
///   POST ?handler=Verificar                 manda la rafaga al servicio, evalua y guarda
/// </summary>
public class IndexModel(
    ContextoHigiene bd,
    ServicioVerificacion verificacion,
    ServicioDeteccion deteccion,
    IOptions<OpcionesEstacion> opciones,
    ILogger<IndexModel> logger) : PageModel
{
    /// <summary>Nombre del equipo cuando el navegador no tiene uno propio.</summary>
    public string DispositivoPorDefecto => opciones.Value.Dispositivo;

    /// <summary>Si se espera a que la persona este dentro de la silueta (appsettings.json).</summary>
    public bool ExigirEncuadre => opciones.Value.ExigirEncuadre;

    public void OnGet()
    {
    }

    public async Task<IActionResult> OnGetEmpleadoAsync(string? numero, CancellationToken ct)
    {
        numero = numero?.Trim();
        if (string.IsNullOrEmpty(numero) || numero.Length > 10 || !numero.All(char.IsAsciiDigit))
            return Error(400, "Escriba su número de empleado.");

        var empleado = await bd.Empleados.AsNoTracking()
            .Include(e => e.Area).ThenInclude(a => a!.Requisitos)
            .FirstOrDefaultAsync(e => e.NumeroEmpleado == numero, ct);

        if (empleado is null)
            return Error(404, $"No encontramos el número {numero}. Revíselo e intente de nuevo.");
        if (!empleado.Activo)
            return Error(404, $"El número {numero} no está activo. Avise al encargado.");

        return new JsonResult(new
        {
            id = empleado.Id,
            nombre = empleado.Nombre,
            puesto = empleado.Puesto,
            area = empleado.Area!.Nombre,
            // En el orden de las prendas (gorra, cubrebocas, mandil), no alfabetico.
            requisitos = empleado.Area.Requisitos.Where(r => r.Obligatorio).Select(r => r.Clase).Order().Select(c => c.ToString()),
        });
    }

    /// <summary>No guarda nada: solo le dice a la pantalla si ya puede tomar las fotos.</summary>
    public async Task<IActionResult> OnPostEncuadreAsync(IFormFile? cuadro, CancellationToken ct)
    {
        if (cuadro is null)
            return Error(400, "No llegó la imagen de la cámara.");
        try
        {
            var encuadre = await deteccion.RevisarEncuadreAsync(cuadro, ct);
            return new JsonResult(new { listo = encuadre.Listo, indicacion = encuadre.Indicacion });
        }
        catch (ServicioDeteccionNoDisponible e)
        {
            logger.LogWarning("Encuadre sin revisar: {Motivo}", e.Message);
            return Error(503, "No se pudo revisar la posición.");
        }
    }

    public async Task<IActionResult> OnPostVerificarAsync(int empleadoId, string? dispositivo, List<IFormFile> cuadros, CancellationToken ct)
    {
        if (cuadros.Count == 0 || cuadros.Count > ServicioVerificacion.MaxCuadros)
            return Error(400, "No llegaron las fotos de la cámara. Intente de nuevo.");

        var empleado = await bd.Empleados
            .Include(e => e.Area).ThenInclude(a => a!.Requisitos)
            .FirstOrDefaultAsync(e => e.Id == empleadoId && e.Activo, ct);
        if (empleado is null)
            return Error(404, "No encontramos al empleado. Escriba su número de nuevo.");

        VerificacionHecha hecha;
        try
        {
            hecha = await verificacion.VerificarAsync(empleado,
                string.IsNullOrWhiteSpace(dispositivo) ? DispositivoPorDefecto : dispositivo, cuadros, ct);
        }
        catch (ImagenesNoValidas)
        {
            return Error(400, "Las fotos de la cámara no se pudieron leer. No se guardó ningún registro. Intente de nuevo.");
        }
        catch (ServicioDeteccionNoDisponible e)
        {
            // No se guardo nada: no se puede registrar que alguien cumplio sin haberlo verificado.
            logger.LogWarning("Verificacion sin registrar: {Motivo}", e.Message);
            return Error(503, "No se pudo revisar su equipo en este momento. No se guardó ningún registro. " +
                              "Intente de nuevo o avise al encargado.");
        }

        return new JsonResult(new
        {
            id = hecha.Verificacion.Id,
            cumple = hecha.Resultado.Cumple,
            nombre = empleado.Nombre,
            area = empleado.Area!.Nombre,
            faltan = hecha.Resultado.Faltan.Select(c => c.ToString()),
            faltanTexto = EvaluadorCumplimiento.UnirConY(hecha.Resultado.Faltan),
            mensajeVoz = hecha.MensajeVoz,
            prendas = hecha.Respuesta.Detecciones.Select(d => new
            {
                clase = d.Clase.ToString(),
                detectado = d.Detectado,
                obligatoria = hecha.Obligatorias.Contains(d.Clase),
                confianza = d.Confianza,
            }),
            imagen = "data:image/jpeg;base64," + hecha.Respuesta.ImagenAnotadaBase64,
        });
    }

    private static JsonResult Error(int codigo, string mensaje) =>
        new(new { error = mensaje }) { StatusCode = codigo };
}
