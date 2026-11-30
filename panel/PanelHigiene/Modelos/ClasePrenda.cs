namespace PanelHigiene.Modelos;

/// <summary>
/// Prendas que detecta el modelo YOLO. Los nombres son exactamente las clases del modelo
/// (en minusculas) y asi se guardan en la base de datos, como texto.
/// </summary>
public enum ClasePrenda
{
    gorra,
    cubrebocas,
    mandil
}
