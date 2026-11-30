using Microsoft.EntityFrameworkCore;
using PanelHigiene.Modelos;

namespace PanelHigiene.Datos;

/// <summary>Acceso a la base de datos del panel (SQL Server).</summary>
public class ContextoHigiene(DbContextOptions<ContextoHigiene> opciones) : DbContext(opciones)
{
    public DbSet<Area> Areas => Set<Area>();
    public DbSet<Empleado> Empleados => Set<Empleado>();
    public DbSet<RequisitoArea> RequisitosArea => Set<RequisitoArea>();
    public DbSet<Verificacion> Verificaciones => Set<Verificacion>();
    public DbSet<DetalleVerificacion> DetallesVerificacion => Set<DetalleVerificacion>();

    // Las clases se guardan como texto ("gorra", "cubrebocas", "mandil"), no como numero.
    private const string ChequeoClase = "[Clase] IN ('gorra', 'cubrebocas', 'mandil')";

    protected override void OnModelCreating(ModelBuilder modelo)
    {
        modelo.Entity<Area>(t =>
        {
            t.ToTable("Areas");
            t.Property(a => a.Nombre).HasMaxLength(100).IsRequired();
            t.HasIndex(a => a.Nombre).IsUnique();
        });

        modelo.Entity<Empleado>(t =>
        {
            t.ToTable("Empleados");
            t.Property(e => e.NumeroEmpleado).HasMaxLength(10).IsRequired();
            t.HasIndex(e => e.NumeroEmpleado).IsUnique();
            t.Property(e => e.Nombre).HasMaxLength(150).IsRequired();
            t.Property(e => e.Puesto).HasMaxLength(100).IsRequired();
            t.Property(e => e.FechaAlta).HasColumnType("datetime2(0)").HasDefaultValueSql("GETDATE()");

            // No se puede borrar un area que todavia tiene empleados.
            t.HasOne(e => e.Area).WithMany(a => a.Empleados)
                .HasForeignKey(e => e.AreaId).OnDelete(DeleteBehavior.Restrict);
        });

        modelo.Entity<RequisitoArea>(t =>
        {
            t.ToTable("RequisitosArea", x => x.HasCheckConstraint("CK_RequisitosArea_Clase", ChequeoClase));
            t.Property(r => r.Clase).HasConversion<string>().HasMaxLength(20);

            // Una sola regla por area y prenda.
            t.HasIndex(r => new { r.AreaId, r.Clase }).IsUnique();

            t.HasOne(r => r.Area).WithMany(a => a.Requisitos)
                .HasForeignKey(r => r.AreaId).OnDelete(DeleteBehavior.Cascade);
        });

        modelo.Entity<Verificacion>(t =>
        {
            t.ToTable("Verificaciones");
            t.Property(v => v.FechaHora).HasColumnType("datetime2(0)");
            t.Property(v => v.RutaImagenAnotada).HasMaxLength(260);
            t.Property(v => v.UmbralUsado).HasPrecision(4, 3);
            t.Property(v => v.VersionModelo).HasMaxLength(50).IsRequired();
            t.Property(v => v.Dispositivo).HasMaxLength(100).IsRequired();

            // Los tableros filtran por fecha y por empleado.
            t.HasIndex(v => v.FechaHora).HasDatabaseName("IX_Verificaciones_FechaHora");
            t.HasIndex(v => v.EmpleadoId).HasDatabaseName("IX_Verificaciones_EmpleadoId");

            // El historial de un empleado no se borra con el.
            t.HasOne(v => v.Empleado).WithMany(e => e.Verificaciones)
                .HasForeignKey(v => v.EmpleadoId).OnDelete(DeleteBehavior.Restrict);
        });

        modelo.Entity<DetalleVerificacion>(t =>
        {
            t.ToTable("DetallesVerificacion", x => x.HasCheckConstraint("CK_DetallesVerificacion_Clase", ChequeoClase));
            t.Property(d => d.Clase).HasConversion<string>().HasMaxLength(20);
            t.Property(d => d.Confianza).HasPrecision(5, 4);
            t.Property(d => d.CoordenadasCaja).HasMaxLength(500);

            // Un renglon por prenda en cada verificacion.
            t.HasIndex(d => new { d.VerificacionId, d.Clase }).IsUnique();

            t.HasOne(d => d.Verificacion).WithMany(v => v.Detalles)
                .HasForeignKey(d => d.VerificacionId).OnDelete(DeleteBehavior.Cascade);
        });
    }
}
