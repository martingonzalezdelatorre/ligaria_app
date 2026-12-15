using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Migrations.LigariaIa
{
    /// <inheritdoc />
    public partial class EntrenosConvocatorias : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "convocatoria",
                columns: table => new
                {
                    encuentro_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    jugador_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    equipo_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    convocado = table.Column<bool>(type: "bit", nullable: false),
                    asiste = table.Column<bool>(type: "bit", nullable: true),
                    respondido_por = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    respondido_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_convocatoria", x => new { x.encuentro_id, x.jugador_id });
                    table.ForeignKey(
                        name: "FK_convocatoria_encuentro_encuentro_id",
                        column: x => x.encuentro_id,
                        principalTable: "encuentro",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_convocatoria_equipo_equipo_id",
                        column: x => x.equipo_id,
                        principalTable: "equipo",
                        principalColumn: "id");
                    table.ForeignKey(
                        name: "FK_convocatoria_jugador_jugador_id",
                        column: x => x.jugador_id,
                        principalTable: "jugador",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "entreno",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    equipo_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    creado_por = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    fecha_hora = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false),
                    duracion_min = table.Column<short>(type: "smallint", nullable: true),
                    lugar = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: true),
                    notas = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_entreno", x => x.id);
                    table.CheckConstraint("ck_entreno_duracion", "[duracion_min] IS NULL OR [duracion_min] BETWEEN 5 AND 600");
                    table.ForeignKey(
                        name: "FK_entreno_equipo_equipo_id",
                        column: x => x.equipo_id,
                        principalTable: "equipo",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_convocatoria_equipo_id",
                table: "convocatoria",
                column: "equipo_id");

            migrationBuilder.CreateIndex(
                name: "IX_convocatoria_jugador_id",
                table: "convocatoria",
                column: "jugador_id");

            migrationBuilder.CreateIndex(
                name: "IX_entreno_equipo_id_fecha_hora",
                table: "entreno",
                columns: new[] { "equipo_id", "fecha_hora" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "convocatoria");

            migrationBuilder.DropTable(
                name: "entreno");
        }
    }
}
