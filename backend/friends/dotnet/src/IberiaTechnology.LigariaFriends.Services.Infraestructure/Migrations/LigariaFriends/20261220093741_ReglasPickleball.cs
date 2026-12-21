using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Migrations.LigariaFriends
{
    /// <inheritdoc />
    public partial class ReglasPickleball : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "incidencia",
                table: "partido",
                type: "nvarchar(30)",
                maxLength: 30,
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "incidencia_justificada",
                table: "partido",
                type: "bit",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<int>(
                name: "puntos_juego",
                table: "liga",
                type: "int",
                nullable: false,
                defaultValue: 11);

            migrationBuilder.AddCheckConstraint(
                name: "ck_liga_puntos_juego",
                table: "liga",
                sql: "[puntos_juego] IN (11, 15, 21)");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "ck_liga_puntos_juego",
                table: "liga");

            migrationBuilder.DropColumn(
                name: "incidencia",
                table: "partido");

            migrationBuilder.DropColumn(
                name: "incidencia_justificada",
                table: "partido");

            migrationBuilder.DropColumn(
                name: "puntos_juego",
                table: "liga");
        }
    }
}
