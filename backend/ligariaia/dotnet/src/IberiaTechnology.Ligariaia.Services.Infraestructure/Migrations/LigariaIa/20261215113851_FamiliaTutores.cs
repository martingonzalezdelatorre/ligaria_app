using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Migrations.LigariaIa
{
    /// <inheritdoc />
    public partial class FamiliaTutores : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "nombre_contacto",
                table: "invitacion",
                type: "nvarchar(160)",
                maxLength: 160,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "parentesco",
                table: "invitacion",
                type: "nvarchar(40)",
                maxLength: 40,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "telefono_contacto",
                table: "invitacion",
                type: "nvarchar(40)",
                maxLength: 40,
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "nombre_contacto",
                table: "invitacion");

            migrationBuilder.DropColumn(
                name: "parentesco",
                table: "invitacion");

            migrationBuilder.DropColumn(
                name: "telefono_contacto",
                table: "invitacion");
        }
    }
}
