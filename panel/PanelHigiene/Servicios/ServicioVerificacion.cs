using System.Text.Json;
using PanelHigiene.Datos;
using PanelHigiene.Modelos;

namespace PanelHigiene.Servicios;

/// <summary>Lo que queda de una verificacion ya guardada.</summary>
public record VerificacionHecha(
    Verificacion Verificacion,
    Empleado Empleado,
    ResultadoCumplimiento Resultado,
    RespuestaDeteccion Respuesta,
    IReadOnlySet<ClasePrenda> Obligatorias)
{
    public string MensajeVoz => EvaluadorCumplimiento.MensajeVoz(Empleado.Nombre, Resultado);
}

/// <summary>
/// El flujo completo de una verificacion, igual para la Estacion (pagina) y la app (API):
/// 1) manda los cuadros al servicio de Python, 2) cruza lo detectado con lo que exige el area,
/// 3) guarda la imagen ANOTADA y el registro con sus detalles.
/// Si el servicio falla, lanza ServicioDeteccionNoDisponible y NO se guarda nada: no se puede
/// registrar que alguien cumplio sin haberlo verificado.
/// </summary>
public class ServicioVerificacion(ContextoHigiene bd, ServicioDeteccion servicio, AlmacenEvidencias evidencias)
{
    public const int MaxCuadros = 10;

    /// <param name="empleado">Activo, con Area y Area.Requisitos cargados (y rastreado por EF).</param>
    public async Task<VerificacionHecha> VerificarAsync(Empleado empleado, string dispositivo,
        IReadOnlyCollection<IFormFile> cuadros, CancellationToken ct)
    {
        var area = empleado.Area ?? throw new InvalidOperationException("El empleado debe traer su area cargada.");
        var obligatorias = area.PrendasObligatorias.ToHashSet();

        // 1. Detectar.
        var respuesta = await servicio.DetectarAsync(cuadros, obligatorias, ct);
        byte[] imagenAnotada;
        try
        {
            imagenAnotada = Convert.FromBase64String(respuesta.ImagenAnotadaBase64);
        }
        catch (FormatException e)
        {
            throw new ServicioDeteccionNoDisponible("La imagen anotada del servicio no se pudo leer.", e);
        }

        // 2. Cruzar contra lo que exige su area.
        var resultado = EvaluadorCumplimiento.Evaluar(area.Requisitos, respuesta.Detecciones);

        // 3. Guardar la evidencia y el registro.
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
            Dispositivo = Recortar(dispositivo.Trim(), 100),
            CuadrosEvaluados = respuesta.CuadrosEvaluados,
            Detalles = respuesta.Detecciones.Select(d => new DetalleVerificacion
            {
                Clase = d.Clase,
                Detectado = d.Detectado,
                Obligatoria = obligatorias.Contains(d.Clase), // lo que se exigia EN ESTE MOMENTO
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

        return new VerificacionHecha(verificacion, empleado, resultado, respuesta, obligatorias);
    }

    private static string Recortar(string texto, int maximo) => texto.Length <= maximo ? texto : texto[..maximo];
}
