using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Migrations.LigariaFriends
{
    /// <inheritdoc />
    public partial class TarifasClub : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "tarifa_club",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    comercio_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(60)", maxLength: 60, nullable: false),
                    dias = table.Column<int>(type: "int", nullable: false),
                    desde_min = table.Column<int>(type: "int", nullable: false),
                    hasta_min = table.Column<int>(type: "int", nullable: false),
                    precio_hora = table.Column<decimal>(type: "decimal(10,2)", nullable: false),
                    disponible = table.Column<bool>(type: "bit", nullable: false),
                    orden = table.Column<int>(type: "int", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_tarifa_club", x => x.id);
                    table.CheckConstraint("ck_tarifa_horas", "[dias] BETWEEN 1 AND 127 AND [desde_min] >= 0 AND [hasta_min] <= 1440 AND [desde_min] < [hasta_min] AND [precio_hora] >= 0");
                    table.ForeignKey(
                        name: "FK_tarifa_club_comercio_comercio_id",
                        column: x => x.comercio_id,
                        principalTable: "comercio",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_tarifa_club_comercio_id",
                table: "tarifa_club",
                column: "comercio_id");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "tarifa_club");
        }
    }
}
