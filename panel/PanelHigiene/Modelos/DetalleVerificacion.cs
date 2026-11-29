namespace PanelHigiene.Modelos;

/// <summary>
/// Resultado de una prenda dentro de una verificacion. Hay un renglon por cada prenda
/// evaluada, se haya detectado o no.
/// </summary>
public class DetalleVerificacion
{
    public int Id { get; set; }
    public int VerificacionId { get; set; }
    public ClasePrenda Clase { get; set; }
    public bool Detectado { get; set; }

    /// <summary>Si el area del empleado exigia esta prenda AL MOMENTO de la verificacion.
    /// Se guarda (no se recalcula) para que el registro no cambie si despues cambian los
    /// requisitos del area. Una prenda faltante es Obligatoria y no Detectado.</summary>
    public bool Obligatoria { get; set; }

    /// <summary>Confianza (0 a 1) que reporto el servicio. Si la prenda no se detecto, es que tan
    /// cerca estuvo (puede ser 0). Vacia solo si no se conoce.</summary>
    public decimal? Confianza { get; set; }

    /// <summary>Caja de la deteccion en JSON, tal como la da el servicio: [x1, y1, x2, y2] en
    /// pixeles de la imagen anotada. Vacia si no se detecto.</summary>
    public string? CoordenadasCaja { get; set; }

    public Verificacion? Verificacion { get; set; }
}
