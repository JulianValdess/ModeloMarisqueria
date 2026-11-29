using System.Text.Json;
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
/// (wwwroot/js/estacion.js); aqui solo estan los dos pasos que tocan la base y el servicio:
///   GET  ?handler=Empleado&amp;numero=1001   busca al empleado y lo que exige su area
///   POST ?handler=Verificar                 manda la rafaga al servicio, evalua y guarda
/// </summary>
public class IndexModel(
    ContextoHigiene bd,
    ServicioDeteccion servicio,
    AlmacenEvidencias evidencias,
    IOptions<OpcionesEstacion> opciones,
    ILogger<IndexModel> logger) : PageModel
{
    public const int MaxCuadros = 10;

    /// <summary>Nombre del equipo cuando el navegador no tiene uno propio.</summary>
    public string DispositivoPorDefecto => opciones.Value.Dispositivo;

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

    public async Task<IActionResult> OnPostVerificarAsync(int empleadoId, string? dispositivo, List<IFormFile> cuadros, CancellationToken ct)
    {
        if (cuadros.Count == 0 || cuadros.Count > MaxCuadros)
            return Error(400, "No llegaron las fotos de la cámara. Intente de nuevo.");

        var empleado = await bd.Empleados
            .Include(e => e.Area).ThenInclude(a => a!.Requisitos)
            .FirstOrDefaultAsync(e => e.Id == empleadoId && e.Activo, ct);
        if (empleado is null)
            return Error(404, "No encontramos al empleado. Escriba su número de nuevo.");

        var obligatorias = empleado.Area!.Requisitos.Where(r => r.Obligatorio).Select(r => r.Clase).Order().ToList();

        // 1. Detectar. Si el servicio falla, NO se guarda nada: no se puede registrar
        //    que alguien cumplio sin haberlo verificado.
        RespuestaDeteccion respuesta;
        byte[] imagenAnotada;
        try
        {
            respuesta = await servicio.DetectarAsync(cuadros, obligatorias, ct);
            imagenAnotada = Convert.FromBase64String(respuesta.ImagenAnotadaBase64);
        }
        catch (Exception e) when (e is ServicioDeteccionNoDisponible or FormatException)
        {
            logger.LogWarning("Verificacion sin registrar: {Motivo}", e.Message);
            return Error(503, "No se pudo revisar su equipo en este momento. No se guardó ningún registro. " +
                              "Intente de nuevo o avise al encargado.");
        }

        // 2. Cruzar contra lo que exige su area.
        var resultado = EvaluadorCumplimiento.Evaluar(empleado.Area.Requisitos, respuesta.Detecciones);

        // 3. Guardar la evidencia (la imagen ANOTADA) y el registro con sus detalles.
        var ahora = DateTime.Now;
        var ruta = await evidencias.GuardarAsync(imagenAnotada, ahora, ct);
        var verificacion = new Verificacion
        {
            EmpleadoId = empleado.Id,
            FechaHora = ahora,
            Cumple = resultado.Cumple,
            RutaImagenAnotada = ruta,
            UmbralUsado = respuesta.Umbral,
            VersionModelo = Recortar(respuesta.VersionModelo, 50),
            Dispositivo = Recortar(string.IsNullOrWhiteSpace(dispositivo) ? DispositivoPorDefecto : dispositivo.Trim(), 100),
            CuadrosEvaluados = respuesta.CuadrosEvaluados,
            Detalles = respuesta.Detecciones.Select(d => new DetalleVerificacion
            {
                Clase = d.Clase,
                Detectado = d.Detectado,
                Obligatoria = obligatorias.Contains(d.Clase),
                Confianza = Math.Round(d.Confianza, 4),
                CoordenadasCaja = d.Caja is null ? null : JsonSerializer.Serialize(d.Caja),
            }).ToList(),
        };

        try
        {
            bd.Verificaciones.Add(verificacion);
            await bd.SaveChangesAsync(ct);
        }
        catch
        {
            evidencias.Borrar(ruta); // sin registro, la foto no debe quedar huerfana
            throw;
        }

        return new JsonResult(new
        {
            id = verificacion.Id,
            cumple = resultado.Cumple,
            nombre = empleado.Nombre,
            area = empleado.Area.Nombre,
            faltan = resultado.Faltan.Select(c => c.ToString()),
            faltanTexto = EvaluadorCumplimiento.UnirConY(resultado.Faltan),
            mensajeVoz = EvaluadorCumplimiento.MensajeVoz(empleado.Nombre, resultado),
            prendas = respuesta.Detecciones.Select(d => new
            {
                clase = d.Clase.ToString(),
                detectado = d.Detectado,
                obligatoria = obligatorias.Contains(d.Clase),
                confianza = d.Confianza,
            }),
            imagen = "data:image/jpeg;base64," + respuesta.ImagenAnotadaBase64,
        });
    }

    private static JsonResult Error(int codigo, string mensaje) =>
        new(new { error = mensaje }) { StatusCode = codigo };

    private static string Recortar(string texto, int maximo) => texto.Length <= maximo ? texto : texto[..maximo];
}
