using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace PanelHigiene.Datos.Migraciones
{
    /// <inheritdoc />
    public partial class ObligatoriaEnDetalle : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "Obligatoria",
                table: "DetallesVerificacion",
                type: "bit",
                nullable: false,
                defaultValue: false);

            // Las verificaciones que ya existian: se toma lo que exige hoy el area del empleado
            // (es lo mismo que exigia cuando se hicieron, porque los requisitos no han cambiado).
            migrationBuilder.Sql("""
                UPDATE d SET Obligatoria = r.Obligatorio
                FROM DetallesVerificacion d
                JOIN Verificaciones v ON v.Id = d.VerificacionId
                JOIN Empleados e ON e.Id = v.EmpleadoId
                JOIN RequisitosArea r ON r.AreaId = e.AreaId AND r.Clase = d.Clase;
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "Obligatoria",
                table: "DetallesVerificacion");
        }
    }
}
