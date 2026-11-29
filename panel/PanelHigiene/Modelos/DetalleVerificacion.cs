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

    /// <summary>Confianza del modelo (0 a 1). Vacia si el modelo no encontro la prenda.</summary>
    public decimal? Confianza { get; set; }

    /// <summary>Caja de la deteccion en JSON, p. ej. {"x1":10,"y1":20,"x2":110,"y2":90}.
    /// Vacia si no se detecto.</summary>
    public string? CoordenadasCaja { get; set; }

    public Verificacion? Verificacion { get; set; }
}
