using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Migrations.LigariaIa
{
    /// <inheritdoc />
    public partial class DerechosDatosOrganizacion : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "cif",
                table: "organizacion",
                type: "nvarchar(30)",
                maxLength: 30,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "codigo_postal",
                table: "organizacion",
                type: "nvarchar(12)",
                maxLength: 12,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "direccion",
                table: "organizacion",
                type: "nvarchar(200)",
                maxLength: 200,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "email_contacto",
                table: "organizacion",
                type: "nvarchar(254)",
                maxLength: 254,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "provincia",
                table: "organizacion",
                type: "nvarchar(120)",
                maxLength: 120,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "telefono",
                table: "organizacion",
                type: "nvarchar(40)",
                maxLength: 40,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "web",
                table: "organizacion",
                type: "nvarchar(200)",
                maxLength: 200,
                nullable: true);

            migrationBuilder.CreateTable(
                name: "consentimiento_tutor",
                columns: table => new
                {
                    jugador_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    tutor_usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    otorgado_en = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()"),
                    retirado_en = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                    version_texto = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_consentimiento_tutor", x => x.jugador_id);
                    table.ForeignKey(
                        name: "FK_consentimiento_tutor_jugador_jugador_id",
                        column: x => x.jugador_id,
                        principalTable: "jugador",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "consentimiento_tutor");

            migrationBuilder.DropColumn(
                name: "cif",
                table: "organizacion");

            migrationBuilder.DropColumn(
                name: "codigo_postal",
                table: "organizacion");

            migrationBuilder.DropColumn(
                name: "direccion",
                table: "organizacion");

            migrationBuilder.DropColumn(
                name: "email_contacto",
                table: "organizacion");

            migrationBuilder.DropColumn(
                name: "provincia",
                table: "organizacion");

            migrationBuilder.DropColumn(
                name: "telefono",
                table: "organizacion");

            migrationBuilder.DropColumn(
                name: "web",
                table: "organizacion");
        }
    }
}
