using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using PanelHigiene.Datos;

namespace PanelHigiene.Api;

/// <summary>Las áreas, para los filtros de la app.</summary>
[ApiController]
[Route("api/areas")]
[Produces("application/json")]
[Tags("Áreas")]
public class AreasController(ContextoHigiene bd) : ControllerBase
{
    /// <summary>Todas las áreas, por nombre (también las inactivas: pueden tener registros).</summary>
    /// <param name="ct">Cancelación.</param>
    /// <response code="200">Las áreas.</response>
    [HttpGet]
    [ProducesResponseType<List<AreaDto>>(StatusCodes.Status200OK)]
    public Task<List<AreaDto>> Listar(CancellationToken ct) =>
        bd.Areas.AsNoTracking().OrderBy(a => a.Nombre).Select(a => new AreaDto(a.Id, a.Nombre)).ToListAsync(ct);
}
