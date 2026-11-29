using Microsoft.EntityFrameworkCore;
using PanelHigiene.Datos;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddRazorPages();

// Base de datos: la cadena de conexion vive en appsettings.Development.json.
var cadena = builder.Configuration.GetConnectionString("Higiene")
    ?? throw new InvalidOperationException(
        "Falta la cadena de conexion 'Higiene'. Copie appsettings.Development.ejemplo.json a appsettings.Development.json.");
builder.Services.AddDbContext<ContextoHigiene>(o => o.UseSqlServer(cadena));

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
