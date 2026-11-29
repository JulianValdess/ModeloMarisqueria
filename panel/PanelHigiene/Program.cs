using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using PanelHigiene.Datos;
using PanelHigiene.Servicios;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddRazorPages();

// Base de datos: la cadena de conexion vive en appsettings.Development.json.
var cadena = builder.Configuration.GetConnectionString("Higiene")
    ?? throw new InvalidOperationException(
        "Falta la cadena de conexion 'Higiene'. Copie appsettings.Development.ejemplo.json a appsettings.Development.json.");
builder.Services.AddDbContext<ContextoHigiene>(o => o.UseSqlServer(cadena));

// Servicio de deteccion (Python). La URL va en appsettings.json, seccion "ServicioIa".
builder.Services.Configure<OpcionesServicioIa>(builder.Configuration.GetSection("ServicioIa"));
builder.Services.Configure<OpcionesEstacion>(builder.Configuration.GetSection("Estacion"));
builder.Services.AddHttpClient<ServicioDeteccion>((proveedor, http) =>
{
    var opciones = proveedor.GetRequiredService<IOptions<OpcionesServicioIa>>().Value;
    http.BaseAddress = new Uri(opciones.Url.TrimEnd('/') + "/");
    http.Timeout = TimeSpan.FromSeconds(opciones.TiempoEsperaSegundos);
});
builder.Services.AddSingleton<AlmacenEvidencias>();

var app = builder.Build();

// En desarrollo se cargan los datos de prueba (solo si la base esta vacia).
if (app.Environment.IsDevelopment())
{
    using var alcance = app.Services.CreateScope();
    var bd = alcance.ServiceProvider.GetRequiredService<ContextoHigiene>();
    SembradorDatos.Sembrar(bd, app.Logger);
}

if (!app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/Error");
    app.UseHsts();
}

app.UseHttpsRedirection();
app.UseRouting();
app.UseAuthorization();

app.MapStaticAssets();
app.MapRazorPages()
   .WithStaticAssets();

app.Run();
