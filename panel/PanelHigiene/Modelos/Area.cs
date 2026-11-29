namespace PanelHigiene.Modelos;

/// <summary>Area de trabajo de la marisqueria (Cocina, Barra, Servicio a mesas...).</summary>
public class Area
{
    public int Id { get; set; }
    public string Nombre { get; set; } = "";
    public bool Activa { get; set; } = true;

    public List<Empleado> Empleados { get; set; } = [];

    /// <summary>Prendas que exige esta area.</summary>
    public List<RequisitoArea> Requisitos { get; set; } = [];
}
