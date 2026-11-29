namespace PanelHigiene.Modelos;

/// <summary>Una revision del equipo de higiene de un empleado frente a la camara.</summary>
public class Verificacion
{
    public int Id { get; set; }
    public int EmpleadoId { get; set; }

    /// <summary>Fecha y hora local en que se hizo la verificacion.</summary>
    public DateTime FechaHora { get; set; }

    /// <summary>Verdadero si trae todas las prendas obligatorias de su area.</summary>
    public bool Cumple { get; set; }

    /// <summary>Ruta de la foto con las cajas dibujadas por el modelo (evidencia).</summary>
    public string? RutaImagenAnotada { get; set; }

    /// <summary>Confianza minima (0 a 1) para dar una prenda por detectada.</summary>
    public decimal UmbralUsado { get; set; }

    /// <summary>Version de los pesos del modelo que se uso (p. ej. "v1.0").</summary>
    public string VersionModelo { get; set; } = "";

    /// <summary>Equipo desde el que se hizo (p. ej. "Panel cocina", "App movil").</summary>
    public string Dispositivo { get; set; } = "";

    /// <summary>Cuantos cuadros (fotos) de la camara se analizaron para decidir.</summary>
    public int CuadrosEvaluados { get; set; }

    public Empleado? Empleado { get; set; }
    public List<DetalleVerificacion> Detalles { get; set; } = [];
}
