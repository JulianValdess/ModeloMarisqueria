using System.Text.Json;
using System.Text.Json.Serialization;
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
builder.Services.AddScoped<ServicioVerificacion>();
builder.Services.AddScoped<IndicadoresTableros>();

// Web API para la app Flutter (controladores en la carpeta Api/). Sin autenticacion: es un
// proyecto escolar y la identificacion es solo por numero de empleado.
builder.Services.AddControllers()
    .AddJsonOptions(o => o.JsonSerializerOptions.Converters.Add(new JsonStringEnumConverter(JsonNamingPolicy.CamelCase)));
builder.Services.AddProblemDetails();
builder.Services.AddOpenApi(o => o.AddDocumentTransformer((documento, _, _) =>
{
    documento.Info.Title = "Panel de Higiene · API";
    documento.Info.Version = "v1";
    documento.Info.Description =
        "API que consume la app móvil. La app nunca habla con el servicio de Python: todo pasa por aquí. " +
        "Sin autenticación (proyecto escolar): la identificación es solo por número de empleado. " +
        "Las fechas y horas son locales. Los errores vienen como ProblemDetails (RFC 9457) con el mensaje en «detail».";
    return Task.CompletedTask;
}));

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

// API y su documentacion: /openapi/v1.json (descripcion) y /swagger (pantalla para probarla).
// Swagger UI viene dentro del paquete (sin CDN), asi funciona sin internet.
app.MapControllers();
app.MapOpenApi();
app.UseSwaggerUI(o =>
{
    o.SwaggerEndpoint("/openapi/v1.json", "Panel de Higiene · API v1");
    o.RoutePrefix = "swagger";
    o.DocumentTitle = "Panel de Higiene · API";
});

app.Run();
