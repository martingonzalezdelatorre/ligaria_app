using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Migrations.LigariaIa
{
    /// <inheritdoc />
    public partial class Suscripciones : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "nota_facturacion",
                table: "organizacion",
                type: "nvarchar(500)",
                maxLength: 500,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "plan",
                table: "organizacion",
                type: "nvarchar(20)",
                maxLength: 20,
                nullable: false,
                defaultValue: "EXENTO");

            migrationBuilder.AddColumn<DateTimeOffset>(
                name: "prueba_hasta",
                table: "organizacion",
                type: "datetimeoffset",
                nullable: true);

            migrationBuilder.AddColumn<DateTimeOffset>(
                name: "suscripcion_hasta",
                table: "organizacion",
                type: "datetimeoffset",
                nullable: true);

            migrationBuilder.CreateTable(
                name: "pago_suscripcion",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    organizacion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    fecha = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false),
                    plan = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                    importe = table.Column<decimal>(type: "decimal(10,2)", precision: 10, scale: 2, nullable: false),
                    periodo_desde = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false),
                    periodo_hasta = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false),
                    referencia = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: true),
                    registrado_por = table.Column<Guid>(type: "uniqueidentifier", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_pago_suscripcion", x => x.id);
                    table.ForeignKey(
                        name: "FK_pago_suscripcion_organizacion_organizacion_id",
                        column: x => x.organizacion_id,
                        principalTable: "organizacion",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_pago_suscripcion_organizacion_id_fecha",
                table: "pago_suscripcion",
                columns: new[] { "organizacion_id", "fecha" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "pago_suscripcion");

            migrationBuilder.DropColumn(
                name: "nota_facturacion",
                table: "organizacion");

            migrationBuilder.DropColumn(
                name: "plan",
                table: "organizacion");

            migrationBuilder.DropColumn(
                name: "prueba_hasta",
                table: "organizacion");

            migrationBuilder.DropColumn(
                name: "suscripcion_hasta",
                table: "organizacion");
        }
    }
}
