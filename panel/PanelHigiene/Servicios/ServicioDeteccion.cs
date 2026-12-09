using System.Net.Http.Headers;
using System.Text.Json;
using PanelHigiene.Modelos;

namespace PanelHigiene.Servicios;

/// <summary>Configuracion del servicio de Python (seccion "ServicioIa" de appsettings.json).</summary>
public class OpcionesServicioIa
{
    /// <summary>Direccion del servicio, p. ej. http://localhost:8000</summary>
    public string Url { get; set; } = "http://localhost:8000";

    /// <summary>Cuanto se espera la respuesta antes de darlo por caido.</summary>
    public int TiempoEsperaSegundos { get; set; } = 20;
}

/// <summary>Lo que devuelve POST /detectar (la forma esta en servicio-ia/README.md).</summary>
public record RespuestaDeteccion(
    string VersionModelo,
    decimal Umbral,
    int CuadrosEvaluados,
    List<DeteccionPrenda> Detecciones,
    string ImagenAnotadaBase64);

public record DeteccionPrenda(ClasePrenda Clase, bool Detectado, decimal Confianza, int[]? Caja);

/// <summary>Lo que devuelve POST /encuadre: si la persona esta bien colocada y, si no, que corregir
/// ("alejese", "centrese"...; la lista esta en servicio-ia/README.md).</summary>
public record RespuestaEncuadre(bool Listo, string Indicacion);

/// <summary>El servicio no respondio, respondio con error o con algo que no se entiende.
/// En cualquiera de esos casos NO se registra la verificacion.</summary>
public class ServicioDeteccionNoDisponible(string motivo, Exception? causa = null) : Exception(motivo, causa);

/// <summary>El servicio respondio, pero rechazo alguna imagen (no es una imagen valida). Tampoco
/// se registra nada; la diferencia es que el problema esta en lo que se mando, no en el servicio.</summary>
public class ImagenesNoValidas(string motivo) : Exception(motivo);

/// <summary>Cliente del servicio de deteccion de Python.</summary>
public class ServicioDeteccion(HttpClient http, ILogger<ServicioDeteccion> logger)
{
    private static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower };

    // Lo que viene del JSON, antes de validarlo.
    private record RespuestaCruda(string? VersionModelo, decimal Umbral, int CuadrosEvaluados,
        List<DeteccionCruda>? Detecciones, string? ImagenAnotadaBase64);

    private record DeteccionCruda(string? Clase, bool Detectado, decimal Confianza, int[]? Caja);

    /// <summary>
    /// Manda los cuadros de la rafaga y devuelve que prendas se detectaron. Las prendas
    /// obligatorias del area solo sirven para que la franja de la imagen anotada diga lo mismo
    /// que el registro (si no, a un mesero le pondria "FALTA: cubrebocas" aunque no lo necesite).
    /// </summary>
    public async Task<RespuestaDeteccion> DetectarAsync(
        IEnumerable<IFormFile> cuadros, IReadOnlyCollection<ClasePrenda> obligatorias, CancellationToken ct)
    {
        using var formulario = new MultipartFormDataContent();
        if (obligatorias.Count == 0)
            formulario.Add(new StringContent(""), "obligatorias"); // un valor vacio = el area no exige nada
        foreach (var clase in obligatorias)
            formulario.Add(new StringContent(clase.ToString()), "obligatorias");

        foreach (var cuadro in cuadros)
        {
            var contenido = new StreamContent(cuadro.OpenReadStream());
            contenido.Headers.ContentType = new MediaTypeHeaderValue(
                string.IsNullOrEmpty(cuadro.ContentType) ? "image/jpeg" : cuadro.ContentType);
            formulario.Add(contenido, "imagenes", cuadro.FileName);
        }

        HttpResponseMessage respuesta;
        try
        {
            respuesta = await http.PostAsync("detectar", formulario, ct);
        }
        catch (Exception e) when (e is HttpRequestException || (e is TaskCanceledException && !ct.IsCancellationRequested))
        {
            logger.LogWarning(e, "El servicio de deteccion no respondio en {Url}", http.BaseAddress);
            throw new ServicioDeteccionNoDisponible("El servicio de detección no responde.", e);
        }

        using (respuesta)
        {
            if (!respuesta.IsSuccessStatusCode)
            {
                var detalle = await respuesta.Content.ReadAsStringAsync(ct);
                logger.LogWarning("El servicio de deteccion respondio {Codigo}: {Detalle}", (int)respuesta.StatusCode, detalle);

                // 400 = el servicio funciona, pero no pudo leer alguna imagen (no es JPEG/PNG, viene vacia...).
                // Es un problema de lo que se mando, no del servicio: se avisa distinto.
                if (respuesta.StatusCode == System.Net.HttpStatusCode.BadRequest)
                    throw new ImagenesNoValidas("Alguna de las imágenes no se pudo leer. Mande fotos JPEG o PNG.");

                throw new ServicioDeteccionNoDisponible($"El servicio de detección respondió con un error ({(int)respuesta.StatusCode}).");
            }

            RespuestaCruda? cruda;
            try
            {
                cruda = await respuesta.Content.ReadFromJsonAsync<RespuestaCruda>(Json, ct);
            }
            catch (JsonException e)
            {
                throw new ServicioDeteccionNoDisponible("La respuesta del servicio de detección no se pudo leer.", e);
            }

            return Validar(cruda);
        }
    }

    /// <summary>
    /// Pregunta si la persona esta bien colocada para la foto. Solo ayuda a tomarla: no decide si
    /// cumple ni guarda nada. Se espera poco, porque la Estacion pregunta varias veces por segundo.
    /// </summary>
    public async Task<RespuestaEncuadre> RevisarEncuadreAsync(IFormFile cuadro, CancellationToken ct)
    {
        using var limite = CancellationTokenSource.CreateLinkedTokenSource(ct);
        limite.CancelAfter(TimeSpan.FromSeconds(4));

        using var formulario = new MultipartFormDataContent();
        var contenido = new StreamContent(cuadro.OpenReadStream());
        contenido.Headers.ContentType = new MediaTypeHeaderValue("image/jpeg");
        formulario.Add(contenido, "imagen", "cuadro.jpg");

        try
        {
            using var respuesta = await http.PostAsync("encuadre", formulario, limite.Token);
            respuesta.EnsureSuccessStatusCode();
            var encuadre = await respuesta.Content.ReadFromJsonAsync<RespuestaEncuadre>(Json, limite.Token);
            return string.IsNullOrEmpty(encuadre?.Indicacion)
                ? throw new ServicioDeteccionNoDisponible("La respuesta del encuadre está incompleta.")
                : encuadre;
        }
        catch (Exception e) when (e is HttpRequestException or JsonException
                                  || (e is OperationCanceledException && !ct.IsCancellationRequested))
        {
            throw new ServicioDeteccionNoDisponible("No se pudo revisar el encuadre.", e);
        }
    }

    /// <summary>Revisa que la respuesta traiga las tres prendas y la imagen. Si no, no se confia en ella.</summary>
    private static RespuestaDeteccion Validar(RespuestaCruda? cruda)
    {
        if (cruda?.Detecciones is null || string.IsNullOrEmpty(cruda.ImagenAnotadaBase64) || string.IsNullOrEmpty(cruda.VersionModelo))
            throw new ServicioDeteccionNoDisponible("La respuesta del servicio de detección está incompleta.");

        var detecciones = new List<DeteccionPrenda>();
        foreach (var d in cruda.Detecciones)
        {
            if (!Enum.TryParse<ClasePrenda>(d.Clase, ignoreCase: false, out var clase) || !Enum.IsDefined(clase))
                throw new ServicioDeteccionNoDisponible($"El servicio de detección devolvió una prenda desconocida: '{d.Clase}'.");
            detecciones.Add(new DeteccionPrenda(clase, d.Detectado, d.Confianza, d.Caja));
        }

        var faltantes = Enum.GetValues<ClasePrenda>().Except(detecciones.Select(d => d.Clase)).ToList();
        if (faltantes.Count > 0)
            throw new ServicioDeteccionNoDisponible($"El servicio de detección no evaluó: {string.Join(", ", faltantes)}.");

        return new RespuestaDeteccion(cruda.VersionModelo, cruda.Umbral, cruda.CuadrosEvaluados, detecciones, cruda.ImagenAnotadaBase64);
    }
}
