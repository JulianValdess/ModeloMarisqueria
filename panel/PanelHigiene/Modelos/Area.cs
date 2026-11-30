namespace PanelHigiene.Modelos;

/// <summary>Area de trabajo de la marisqueria (Cocina, Barra, Servicio a mesas...).</summary>
public class Area
{
    public int Id { get; set; }
    public string Nombre { get; set; } = "";
    public bool Activa { get; set; } = true;

    public List<Empleado> Empleados { get; set; } = [];

    /// <summary>Prendas que exige esta area. Siempre hay un renglon por prenda.</summary>
    public List<RequisitoArea> Requisitos { get; set; } = [];

    public const string ErrorSinPrendas = "El área debe exigir al menos una prenda.";

    /// <summary>
    /// Marca que prendas son obligatorias en el area. Deja siempre los tres renglones
    /// (gorra, cubrebocas, mandil) y no permite que el area quede sin ninguna obligatoria.
    /// Cambiar los requisitos no altera las verificaciones anteriores: cada una guardo lo
    /// que se exigia en su momento (DetalleVerificacion.Obligatoria).
    /// </summary>
    public void FijarRequisitos(IReadOnlyCollection<ClasePrenda> obligatorias)
    {
        if (obligatorias.Count == 0)
            throw new InvalidOperationException(ErrorSinPrendas);

        foreach (var clase in Enum.GetValues<ClasePrenda>())
        {
            var requisito = Requisitos.FirstOrDefault(r => r.Clase == clase);
            if (requisito is null)
            {
                requisito = new RequisitoArea { Clase = clase };
                Requisitos.Add(requisito);
            }
            requisito.Obligatorio = obligatorias.Contains(clase);
        }
    }

    public IEnumerable<ClasePrenda> PrendasObligatorias =>
        Requisitos.Where(r => r.Obligatorio).Select(r => r.Clase).Order();
}
