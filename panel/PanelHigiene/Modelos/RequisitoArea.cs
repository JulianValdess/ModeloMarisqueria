namespace PanelHigiene.Modelos;

/// <summary>
/// Una prenda y si es obligatoria en un area. Asi cada area define lo que exige
/// sin dejarlo fijo en el codigo. Hay un renglon por area y prenda.
/// </summary>
public class RequisitoArea
{
    public int Id { get; set; }
    public int AreaId { get; set; }
    public ClasePrenda Clase { get; set; }
    public bool Obligatorio { get; set; }

    public Area? Area { get; set; }
}
