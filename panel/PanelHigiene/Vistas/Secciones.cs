namespace PanelHigiene.Vistas;

/// <summary>Las secciones del panel: el menu y la pagina de inicio salen de esta lista.</summary>
public static class Secciones
{
    public record Seccion(string Titulo, string Pagina, string Icono, string Descripcion);

    public static readonly Seccion[] Todas =
    [
        new("Estación", "/Estacion/Index", "camera", "Verificación del equipo a la entrada de la cocina."),
        new("Registros", "/Registros/Index", "clipboard-list", "Historial de verificaciones con su evidencia."),
        new("Tableros", "/Tableros/Index", "chart-column", "Cumplimiento por día, área y prenda."),
        new("Empleados", "/Empleados/Index", "users", "Quién se verifica y en qué área trabaja."),
        new("Áreas", "/Areas/Index", "map-pin", "Áreas de trabajo y las prendas que exige cada una."),
    ];
}
