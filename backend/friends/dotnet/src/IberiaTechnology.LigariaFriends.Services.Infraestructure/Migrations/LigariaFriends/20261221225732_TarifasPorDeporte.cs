using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Migrations.LigariaFriends
{
    /// <inheritdoc />
    public partial class TarifasPorDeporte : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "deporte",
                table: "tarifa_club",
                type: "nvarchar(20)",
                maxLength: 20,
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "deporte",
                table: "tarifa_club");
        }
    }
}
