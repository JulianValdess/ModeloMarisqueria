using Microsoft.EntityFrameworkCore;
using PanelHigiene.Modelos;

namespace PanelHigiene.Datos;

/// <summary>
/// Llena la base con datos de prueba: 3 areas, sus requisitos y 8 empleados.
/// Solo actua si la tabla de areas esta vacia, asi que se puede correr varias veces.
/// </summary>
public static class SembradorDatos
{
    public static void Sembrar(ContextoHigiene bd, ILogger logger)
    {
        // Si falta aplicar migraciones, las tablas no existen todavia.
        if (bd.Database.GetPendingMigrations().Any())
        {
            logger.LogWarning("Faltan migraciones por aplicar; no se sembraron datos. Corra: dotnet ef database update");
            return;
        }

        if (bd.Areas.Any())
            return;

        var cocina = new Area { Nombre = "Cocina" };
        var barra = new Area { Nombre = "Barra" };
        var servicio = new Area { Nombre = "Servicio a mesas" };

        // Que prendas exige cada area. Se guardan las tres en cada una, con su bandera.
        AgregarRequisitos(cocina, gorra: true, cubrebocas: true, mandil: true);
        AgregarRequisitos(barra, gorra: true, cubrebocas: true, mandil: true);
        AgregarRequisitos(servicio, gorra: false, cubrebocas: true, mandil: true);

        bd.Areas.AddRange(cocina, barra, servicio);

        var hoy = DateTime.Today;
        bd.Empleados.AddRange(
            new Empleado { NumeroEmpleado = "1001", Nombre = "Ana Lopez Ruiz", Puesto = "Cocinera", Area = cocina, FechaAlta = hoy },
            new Empleado { NumeroEmpleado = "1002", Nombre = "Carlos Medina Soto", Puesto = "Ayudante de cocina", Area = cocina, FechaAlta = hoy },
            new Empleado { NumeroEmpleado = "1003", Nombre = "Lucia Herrera Vega", Puesto = "Cocinera", Area = cocina, FechaAlta = hoy },
            new Empleado { NumeroEmpleado = "2001", Nombre = "Jorge Ramirez Diaz", Puesto = "Barman", Area = barra, FechaAlta = hoy },
            new Empleado { NumeroEmpleado = "2002", Nombre = "Sofia Castro Nunez", Puesto = "Ayudante de barra", Area = barra, FechaAlta = hoy },
            new Empleado { NumeroEmpleado = "3001", Nombre = "Miguel Torres Rivas", Puesto = "Mesero", Area = servicio, FechaAlta = hoy },
            new Empleado { NumeroEmpleado = "3002", Nombre = "Paola Jimenez Mora", Puesto = "Mesera", Area = servicio, FechaAlta = hoy },
            new Empleado { NumeroEmpleado = "3003", Nombre = "Diego Flores Cruz", Puesto = "Capitan de meseros", Area = servicio, FechaAlta = hoy, EsSupervisor = true });

        bd.SaveChanges();
        logger.LogInformation("Datos de prueba sembrados: 3 areas y 8 empleados.");
    }

    private static void AgregarRequisitos(Area area, bool gorra, bool cubrebocas, bool mandil)
    {
        area.Requisitos.Add(new RequisitoArea { Clase = ClasePrenda.gorra, Obligatorio = gorra });
        area.Requisitos.Add(new RequisitoArea { Clase = ClasePrenda.cubrebocas, Obligatorio = cubrebocas });
        area.Requisitos.Add(new RequisitoArea { Clase = ClasePrenda.mandil, Obligatorio = mandil });
    }
}
