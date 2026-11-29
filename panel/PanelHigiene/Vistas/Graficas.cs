using System.Globalization;

namespace PanelHigiene.Vistas;

/// <summary>
/// Un valor de una grafica de porcentaje. Valor es 0 a 100, o null si no hubo datos
/// (en ese caso no se dibuja nada: no es lo mismo "sin datos" que "0 %").
/// </summary>
public record PuntoPorcentaje(string Etiqueta, double? Valor, int Total, int Cumplen, string Descripcion);

/// <summary>Grafica de columnas de porcentaje. Con muchas columnas solo se rotulan la mas
/// alta y la mas baja (un numero en cada columna no se lee); el resto va en la tabla.</summary>
public record GraficaColumnas(IReadOnlyList<PuntoPorcentaje> Puntos, string Descripcion);

/// <summary>La version en tabla de una grafica de porcentaje (cada grafica tiene la suya).</summary>
public record TablaDatos(string Encabezado, IReadOnlyList<PuntoPorcentaje> Puntos);

/// <summary>Un renglon del ranking de barras horizontales.</summary>
public record BarraRanking(string Etiqueta, int Valor, double Porcentaje);

/// <summary>
/// Geometria de las graficas SVG del panel (sin librerias). Todas comparten el mismo
/// lienzo (viewBox) para que se vean iguales. Reglas de trazo: lineas de 2px, columnas de
/// maximo 24px con 4px redondeados solo en la punta (cuadradas en la base), cuadricula
/// de 1px solida y discreta.
/// </summary>
public static class Graficas
{
    public const double Ancho = 640;
    public const double Alto = 250;
    public const double MargenIzq = 44;  // marcas del eje Y
    public const double MargenDer = 48;  // espacio para la etiqueta del ultimo valor de la linea
    public const double MargenSup = 22;  // espacio para la etiqueta de valor de la columna mas alta
    public const double MargenInf = 30;  // etiquetas del eje X

    public static double PlotAncho => Ancho - MargenIzq - MargenDer;
    public static double PlotAlto => Alto - MargenSup - MargenInf;
    public static double Base => MargenSup + PlotAlto;

    public static readonly int[] MarcasPorcentaje = [0, 25, 50, 75, 100];

    /// <summary>Coordenada Y de un porcentaje (0 abajo, 100 arriba).</summary>
    public static double Y(double porcentaje) => MargenSup + (1 - porcentaje / 100) * PlotAlto;

    /// <summary>Centro X de la posicion i de n, repartidas en todo el ancho.</summary>
    public static double XCentro(int i, int n) => MargenIzq + (i + 0.5) * (PlotAncho / n);

    public static double Paso(int n) => PlotAncho / n;

    /// <summary>Columna que crece desde la base, con la punta redondeada 4px.</summary>
    public static string Columna(double xCentro, double ancho, double yPunta)
    {
        var x = xCentro - ancho / 2;
        var alto = Base - yPunta;
        var r = Math.Min(4, Math.Min(alto, ancho / 2));
        return F($"M{x},{Base} V{yPunta + r} Q{x},{yPunta} {x + r},{yPunta} H{x + ancho - r} Q{x + ancho},{yPunta} {x + ancho},{yPunta + r} V{Base} Z");
    }

    /// <summary>Barra horizontal que crece desde x0, con la punta derecha redondeada 4px.</summary>
    public static string BarraHorizontal(double x0, double yCentro, double largo, double grosor)
    {
        var y = yCentro - grosor / 2;
        var r = Math.Min(4, Math.Min(largo, grosor / 2));
        return F($"M{x0},{y} H{x0 + largo - r} Q{x0 + largo},{y} {x0 + largo},{y + r} V{y + grosor - r} Q{x0 + largo},{y + grosor} {x0 + largo - r},{y + grosor} H{x0} Z");
    }

    /// <summary>Trazo de una linea de porcentajes. Los dias sin datos cortan la linea.</summary>
    public static string Linea(IReadOnlyList<PuntoPorcentaje> puntos)
    {
        var trazo = new List<string>();
        var nuevoTramo = true;
        for (var i = 0; i < puntos.Count; i++)
        {
            if (puntos[i].Valor is not { } v)
            {
                nuevoTramo = true;
                continue;
            }
            trazo.Add(F($"{(nuevoTramo ? "M" : "L")}{XCentro(i, puntos.Count)},{Y(v)}"));
            nuevoTramo = false;
        }
        return string.Join(" ", trazo);
    }

    /// <summary>Relleno tenue bajo la linea, un tramo por cada racha de dias con datos.</summary>
    public static string Area(IReadOnlyList<PuntoPorcentaje> puntos)
    {
        var tramos = new List<string>();
        var actual = new List<(double x, double y)>();
        void Cerrar()
        {
            if (actual.Count > 1)
                tramos.Add(F($"M{actual[0].x},{Base} ") + string.Join(" ", actual.Select(p => F($"L{p.x},{p.y}"))) + F($" L{actual[^1].x},{Base} Z"));
            actual.Clear();
        }
        for (var i = 0; i < puntos.Count; i++)
        {
            if (puntos[i].Valor is { } v)
                actual.Add((XCentro(i, puntos.Count), Y(v)));
            else
                Cerrar();
        }
        Cerrar();
        return string.Join(" ", tramos);
    }

    /// <summary>Numero con punto decimal (SVG no entiende la coma de es-MX).</summary>
    public static string N(double valor) => valor.ToString("0.##", CultureInfo.InvariantCulture);

    private static string F(FormattableString texto) => texto.ToString(CultureInfo.InvariantCulture);
}
