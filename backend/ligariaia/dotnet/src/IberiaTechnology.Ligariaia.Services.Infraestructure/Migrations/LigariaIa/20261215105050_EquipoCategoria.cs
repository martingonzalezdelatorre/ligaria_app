using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Migrations.LigariaIa
{
    /// <inheritdoc />
    public partial class EquipoCategoria : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "categoria",
                table: "equipo",
                type: "nvarchar(20)",
                maxLength: 20,
                nullable: true);

            migrationBuilder.AddCheckConstraint(
                name: "ck_equipo_categoria",
                table: "equipo",
                sql: "categoria IS NULL OR categoria IN ('BENJAMIN','ALEVIN','INFANTIL','CADETE','JUNIOR','ABSOLUTO','VETERANOS')");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "ck_equipo_categoria",
                table: "equipo");

            migrationBuilder.DropColumn(
                name: "categoria",
                table: "equipo");
        }
    }
}
