namespace PanelHigiene.Servicios;

/// <summary>
/// Racha de dias cumpliendo de un empleado (decision del usuario: que motive a corregir).
///
/// Reglas:
/// - Un dia cuenta como CUMPLIDO si la ULTIMA verificacion de ese dia cumplio. Si en una revision
///   a media jornada le falto el cubrebocas y se lo puso y volvio a verificarse, el dia cuenta.
///   Si no lo corrigio, ese dia corta la racha.
/// - HOY es distinto: si su ultima verificacion de hoy no cumplio, todavia puede corregirlo, asi
///   que hoy no corta la racha (tampoco la suma). Solo suma cuando cumple.
/// - Los dias en que no se verifico (descansos, faltas) NO cortan la racha ni la suman:
///   no hay turnos en el sistema, asi que no se sabe si ese dia le tocaba.
///
/// Ojo: esto es distinto de "dias con incidencia" en Tableros, que cuenta cualquier verificacion
/// que no cumplio (sirve para supervisar; la racha sirve para motivar).
/// </summary>
public static class Racha
{
    /// <param name="dias">Dias en que se verifico y si la ultima verificacion de ese dia cumplio. En cualquier orden.</param>
    public static int DiasSeguidosCumpliendo(IEnumerable<(DateOnly Dia, bool UltimaCumplio)> dias, DateOnly hoy)
    {
        var racha = 0;
        foreach (var (dia, ultimaCumplio) in dias.Where(d => d.Dia <= hoy).OrderByDescending(d => d.Dia))
        {
            if (ultimaCumplio)
                racha++;
            else if (dia == hoy)
                continue; // hoy aun puede corregirlo: no corta
            else
                break;
        }
        return racha;
    }
}
