namespace PanelHigiene.Modelos;

/// <summary>Empleado de la marisqueria. Se identifica solo con su numero, sin contrasena.</summary>
public class Empleado
{
    public int Id { get; set; }

    /// <summary>Numero con el que se identifica en el panel. Es unico. Se guarda como texto
    /// para no perder ceros a la izquierda.</summary>
    public string NumeroEmpleado { get; set; } = "";

    public string Nombre { get; set; } = "";
    public string Puesto { get; set; } = "";
    public int AreaId { get; set; }
    public bool Activo { get; set; } = true;

    /// <summary>En la app movil ve Supervision, Registros, Estadisticas y Verificar. Los demas solo ven
    /// su historial. No es seguridad: no hay contrasena, quien sepa el numero entra.</summary>
    public bool EsSupervisor { get; set; }

    public DateTime FechaAlta { get; set; }

    public Area? Area { get; set; }
    public List<Verificacion> Verificaciones { get; set; } = [];
}
