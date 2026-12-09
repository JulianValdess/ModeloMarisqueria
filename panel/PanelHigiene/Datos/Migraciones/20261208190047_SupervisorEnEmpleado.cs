using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace PanelHigiene.Datos.Migraciones
{
    /// <inheritdoc />
    public partial class SupervisorEnEmpleado : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "EsSupervisor",
                table: "Empleados",
                type: "bit",
                nullable: false,
                defaultValue: false);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "EsSupervisor",
                table: "Empleados");
        }
    }
}
