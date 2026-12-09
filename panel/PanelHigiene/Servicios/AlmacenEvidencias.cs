namespace PanelHigiene.Servicios;

/// <summary>Configuracion de la estacion (seccion "Estacion" de appsettings.json).</summary>
public class OpcionesEstacion
{
    /// <summary>Nombre del equipo si el navegador no manda uno (se puede cambiar con ?dispositivo=...).</summary>
    public string Dispositivo { get; set; } = "Estación cocina";

    /// <summary>Carpeta de las imagenes anotadas. Relativa a la carpeta del panel.
    /// Queda FUERA de wwwroot: son fotos de empleados y no se sirven a cualquiera.</summary>
    public string CarpetaEvidencias { get; set; } = "evidencias";

    /// <summary>Si la Estacion espera a que la persona este dentro de la silueta para tomar las fotos.
    /// Con false toma las fotos tras la cuenta regresiva, sin revisar la posicion.</summary>
    public bool ExigirEncuadre { get; set; } = true;
}

/// <summary>Guarda en disco la imagen anotada de cada verificacion (la evidencia auditable).</summary>
public class AlmacenEvidencias(IWebHostEnvironment entorno, Microsoft.Extensions.Options.IOptions<OpcionesEstacion> opciones)
{
    private string Raiz => Path.GetFullPath(Path.Combine(entorno.ContentRootPath, opciones.Value.CarpetaEvidencias));

    /// <summary>Guarda el JPEG y devuelve su ruta relativa (la que va en la base), p. ej. "2026/11/29/ab12....jpg".</summary>
    public async Task<string> GuardarAsync(byte[] jpeg, DateTime fecha, CancellationToken ct)
    {
        var relativa = Path.Combine(fecha.ToString("yyyy"), fecha.ToString("MM"), fecha.ToString("dd"), $"{Guid.NewGuid():N}.jpg");
        var completa = Path.Combine(Raiz, relativa);
        Directory.CreateDirectory(Path.GetDirectoryName(completa)!);
        await File.WriteAllBytesAsync(completa, jpeg, ct);
        return relativa.Replace('\\', '/');
    }

    /// <summary>
    /// Ruta completa de una imagen guardada, o null si no existe. Revisa que la ruta quede
    /// DENTRO de la carpeta de evidencias (una ruta como "../../appsettings.json" no pasa).
    /// </summary>
    public string? RutaCompleta(string? relativa)
    {
        if (string.IsNullOrWhiteSpace(relativa))
            return null;
        var raiz = Raiz + Path.DirectorySeparatorChar;
        var completa = Path.GetFullPath(Path.Combine(raiz, relativa));
        return completa.StartsWith(raiz, StringComparison.OrdinalIgnoreCase) && File.Exists(completa) ? completa : null;
    }

    /// <summary>Borra una imagen que ya no tiene registro (si fallo el guardado en la base).</summary>
    public void Borrar(string relativa)
    {
        var completa = Path.Combine(Raiz, relativa);
        if (File.Exists(completa))
            File.Delete(completa);
    }
}
