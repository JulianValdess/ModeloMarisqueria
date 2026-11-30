using System.Globalization;
using System.Text;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Rendering;
using Microsoft.EntityFrameworkCore;
using PanelHigiene.Datos;
using PanelHigiene.Htmx;
using PanelHigiene.Modelos;

namespace PanelHigiene.Pages.Registros;

/// <summary>Una fila de la tabla de registros.</summary>
public record FilaRegistro(int Id, DateTime FechaHora, string NumeroEmpleado, string Empleado, string Area,
    bool Cumple, IReadOnlyList<ClasePrenda> Faltaron);

/// <summary>Lo que pinta la parcial _TablaRegistros.</summary>
public record VistaRegistros(IReadOnlyList<FilaRegistro> Filas, int Total, int Pagina, int TotalPaginas, FiltroRegistros Filtro);

/// <summary>
/// Historial de verificaciones, lo mas reciente primero, con filtros, paginacion del lado del
/// servidor y exportacion a CSV. Sigue la convencion de htmx (ver CLAUDE.md).
/// </summary>
public class IndexModel(ContextoHigiene bd) : PaginaHtmx
{
    public const int TamanoPagina = 20;

    public FiltroRegistros Filtro { get; private set; } = new();
    public VistaRegistros Vista { get; private set; } = null!;
    public List<SelectListItem> Areas { get; private set; } = [];

    public async Task<IActionResult> OnGetAsync([FromQuery] FiltroRegistros filtro, int pagina = 1, CancellationToken ct = default)
    {
        Filtro = filtro;
        Vista = await ConsultarAsync(filtro, pagina, ct);

        if (!EsHtmx)
            Areas = (await bd.Areas.AsNoTracking().OrderBy(a => a.Nombre).ToListAsync(ct))
                .Select(a => new SelectListItem(a.Nombre, a.Id.ToString(), a.Id == filtro.Area)).ToList();

        return ParcialOPagina("_TablaRegistros", Vista);
    }

    /// <summary>Descarga en CSV TODO lo que coincide con los filtros (sin paginar).</summary>
    public async Task<IActionResult> OnGetCsvAsync([FromQuery] FiltroRegistros filtro, CancellationToken ct)
    {
        var filas = await filtro.Aplicar(bd.Verificaciones.AsNoTracking())
            .OrderByDescending(v => v.FechaHora).ThenByDescending(v => v.Id)
            .Select(v => new
            {
                v.Id,
                v.FechaHora,
                v.Empleado!.NumeroEmpleado,
                Empleado = v.Empleado.Nombre,
                Area = v.Empleado.Area!.Nombre,
                v.Cumple,
                v.UmbralUsado,
                v.VersionModelo,
                v.Dispositivo,
                v.CuadrosEvaluados,
                Detalles = v.Detalles.Select(d => new { d.Clase, d.Detectado, d.Obligatoria, d.Confianza }).ToList(),
            })
            .ToListAsync(ct);

        var csv = new StringBuilder();
        var prendas = Enum.GetValues<ClasePrenda>();
        csv.AppendLine(string.Join(",", new[]
            {
                "id", "fecha_hora", "numero_empleado", "empleado", "area", "cumple", "faltaron",
            }
            .Concat(prendas.SelectMany(p => new[] { $"{p}_obligatoria", $"{p}_detectada", $"{p}_confianza" }))
            .Concat(["umbral", "version_modelo", "dispositivo", "cuadros_evaluados"])));

        foreach (var f in filas)
        {
            var celdas = new List<string?>
            {
                f.Id.ToString(CultureInfo.InvariantCulture),
                f.FechaHora.ToString("yyyy-MM-dd HH:mm:ss", CultureInfo.InvariantCulture),
                f.NumeroEmpleado,
                f.Empleado,
                f.Area,
                f.Cumple ? "si" : "no",
                string.Join(" y ", f.Detalles.Where(d => d.Obligatoria && !d.Detectado).Select(d => d.Clase).Order()),
            };
            foreach (var p in prendas)
            {
                var d = f.Detalles.FirstOrDefault(x => x.Clase == p);
                celdas.Add(d is null ? "" : d.Obligatoria ? "si" : "no");
                celdas.Add(d is null ? "" : d.Detectado ? "si" : "no");
                celdas.Add(d?.Confianza?.ToString("0.0000", CultureInfo.InvariantCulture));
            }
            celdas.Add(f.UmbralUsado.ToString("0.000", CultureInfo.InvariantCulture));
            celdas.Add(f.VersionModelo);
            celdas.Add(f.Dispositivo);
            celdas.Add(f.CuadrosEvaluados.ToString(CultureInfo.InvariantCulture));
            csv.AppendLine(string.Join(",", celdas.Select(Celda)));
        }

        // UTF-8 con BOM: asi Excel abre bien los acentos.
        var bytes = Encoding.UTF8.GetPreamble().Concat(Encoding.UTF8.GetBytes(csv.ToString())).ToArray();
        return File(bytes, "text/csv; charset=utf-8", $"registros-{DateTime.Now:yyyyMMdd-HHmm}.csv");
    }

    private async Task<VistaRegistros> ConsultarAsync(FiltroRegistros filtro, int pagina, CancellationToken ct)
    {
        var consulta = filtro.Aplicar(bd.Verificaciones.AsNoTracking());

        var total = await consulta.CountAsync(ct);
        var totalPaginas = Math.Max(1, (int)Math.Ceiling(total / (double)TamanoPagina));
        pagina = Math.Clamp(pagina, 1, totalPaginas);

        var filas = await consulta
            .OrderByDescending(v => v.FechaHora).ThenByDescending(v => v.Id)
            .Skip((pagina - 1) * TamanoPagina).Take(TamanoPagina)
            .Select(v => new
            {
                v.Id,
                v.FechaHora,
                v.Empleado!.NumeroEmpleado,
                Empleado = v.Empleado.Nombre,
                Area = v.Empleado.Area!.Nombre,
                v.Cumple,
                Faltaron = v.Detalles.Where(d => d.Obligatoria && !d.Detectado).Select(d => d.Clase).ToList(),
            })
            .ToListAsync(ct);

        return new VistaRegistros(
            filas.Select(f => new FilaRegistro(f.Id, f.FechaHora, f.NumeroEmpleado, f.Empleado, f.Area, f.Cumple,
                f.Faltaron.Order().ToList())).ToList(),
            total, pagina, totalPaginas, filtro);
    }

    /// <summary>Celda de CSV: entre comillas si trae coma, comillas o salto de linea.
    /// Ademas, un texto que empieza con = + - @ se antepone con ' para que Excel no lo
    /// ejecute como formula.</summary>
    private static string Celda(string? valor)
    {
        valor ??= "";
        if (valor.Length > 0 && "=+-@".Contains(valor[0]))
            valor = "'" + valor;
        return valor.IndexOfAny([',', '"', '\n', '\r']) >= 0 ? $"\"{valor.Replace("\"", "\"\"")}\"" : valor;
    }
}
