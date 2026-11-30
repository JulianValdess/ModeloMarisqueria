namespace PanelHigiene.Servicios;

/// <summary>
/// Racha de dias cumpliendo de un empleado.
///
/// Reglas (las mismas ideas que "dias con incidencia" en Tableros):
/// - Un dia cuenta como CUMPLIDO si todas sus verificaciones de ese dia cumplieron
///   (sin incidencias). Un dia con al menos una que no cumplio corta la racha.
/// - Los dias en que no se verifico (descansos, faltas) NO cortan la racha ni la suman:
///   no hay turnos en el sistema, asi que no se sabe si ese dia le tocaba.
/// - Si hoy todavia no se ha verificado, la racha sigue viva desde su ultimo dia verificado.
/// </summary>
public static class Racha
{
    /// <param name="dias">Dias en que se verifico y si ese dia tuvo incidencia. Puede venir en cualquier orden.</param>
    public static int DiasSeguidosCumpliendo(IEnumerable<(DateOnly Dia, bool Incidencia)> dias, DateOnly hoy)
    {
        var racha = 0;
        foreach (var (_, incidencia) in dias.Where(d => d.Dia <= hoy).OrderByDescending(d => d.Dia))
        {
            if (incidencia)
                break;
            racha++;
        }
        return racha;
    }
}
