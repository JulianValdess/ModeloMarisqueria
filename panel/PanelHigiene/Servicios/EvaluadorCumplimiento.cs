using PanelHigiene.Modelos;

namespace PanelHigiene.Servicios;

public record ResultadoCumplimiento(bool Cumple, IReadOnlyList<ClasePrenda> Faltan);

/// <summary>
/// Cruza lo que detecto el modelo contra lo que exige el area del empleado (RequisitosArea).
/// Solo cuentan las prendas OBLIGATORIAS del area: si Servicio a mesas no pide cubrebocas,
/// no importa si lo trae o no.
/// </summary>
public static class EvaluadorCumplimiento
{
    public static ResultadoCumplimiento Evaluar(IEnumerable<RequisitoArea> requisitos, IEnumerable<DeteccionPrenda> detecciones)
    {
        var detectadas = detecciones.Where(d => d.Detectado).Select(d => d.Clase).ToHashSet();
        var faltan = requisitos
            .Where(r => r.Obligatorio && !detectadas.Contains(r.Clase))
            .Select(r => r.Clase)
            .Distinct()
            .Order() // siempre en el mismo orden: gorra, cubrebocas, mandil
            .ToList();
        return new ResultadoCumplimiento(faltan.Count == 0, faltan);
    }

    /// <summary>Lo que se dice en voz alta: "Ana Lopez, equipo completo, puede pasar".</summary>
    public static string MensajeVoz(string nombre, ResultadoCumplimiento resultado) =>
        resultado.Cumple
            ? $"{nombre}, equipo completo, puede pasar"
            : $"{nombre}, falta {UnirConY(resultado.Faltan)}";

    /// <summary>"gorra", "gorra y cubrebocas", "gorra, cubrebocas y mandil".</summary>
    public static string UnirConY(IReadOnlyList<ClasePrenda> prendas)
    {
        var nombres = prendas.Select(p => p.ToString()).ToList();
        return nombres.Count <= 1
            ? string.Join("", nombres)
            : string.Join(", ", nombres[..^1]) + " y " + nombres[^1];
    }
}
