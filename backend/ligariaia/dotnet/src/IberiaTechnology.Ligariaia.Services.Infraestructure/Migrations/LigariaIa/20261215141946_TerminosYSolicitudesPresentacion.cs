using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Migrations.LigariaIa
{
    /// <inheritdoc />
    public partial class TerminosYSolicitudesPresentacion : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTimeOffset>(
                name: "terminos_aceptados_en",
                table: "usuario",
                type: "datetimeoffset",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "terminos_version",
                table: "usuario",
                type: "nvarchar(20)",
                maxLength: 20,
                nullable: true);

            migrationBuilder.CreateTable(
                name: "solicitud_presentacion",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    creado_en = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()"),
                    segmento = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(160)", maxLength: 160, nullable: false),
                    email = table.Column<string>(type: "nvarchar(254)", maxLength: 254, nullable: false),
                    entidad = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: true),
                    telefono = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: true),
                    mensaje = table.Column<string>(type: "nvarchar(2000)", maxLength: 2000, nullable: true),
                    consentimiento = table.Column<bool>(type: "bit", nullable: false),
                    origen = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_solicitud_presentacion", x => x.id);
                    table.CheckConstraint("ck_solicitud_presentacion_segmento", "[segmento] IN ('PADEL', 'TENIS', 'CLUBES', 'ESCUELAS', 'AYUNTAMIENTOS')");
                });

            migrationBuilder.CreateIndex(
                name: "IX_solicitud_presentacion_email_creado_en",
                table: "solicitud_presentacion",
                columns: new[] { "email", "creado_en" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "solicitud_presentacion");

            migrationBuilder.DropColumn(
                name: "terminos_aceptados_en",
                table: "usuario");

            migrationBuilder.DropColumn(
                name: "terminos_version",
                table: "usuario");
        }
    }
}
