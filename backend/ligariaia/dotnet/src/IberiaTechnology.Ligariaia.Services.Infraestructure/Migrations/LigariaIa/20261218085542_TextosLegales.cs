using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Migrations.LigariaIa
{
    /// <inheritdoc />
    public partial class TextosLegales : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "texto_legal",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    organizacion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    titulo = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: false),
                    contenido = table.Column<string>(type: "nvarchar(max)", maxLength: 300, nullable: false),
                    proceso = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    activo = table.Column<bool>(type: "bit", nullable: false),
                    obligatorio = table.Column<bool>(type: "bit", nullable: false),
                    version = table.Column<int>(type: "int", nullable: false),
                    creado_en = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()"),
                    actualizado_en = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_texto_legal", x => x.id);
                    table.CheckConstraint("ck_texto_legal_proceso", "[proceso] IN ('ALTA_JUGADOR', 'INVITACION_TUTOR', 'INSCRIPCION_LIGA', 'USO_IMAGEN')");
                    table.ForeignKey(
                        name: "FK_texto_legal_organizacion_organizacion_id",
                        column: x => x.organizacion_id,
                        principalTable: "organizacion",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "aceptacion_texto_legal",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    texto_legal_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    version = table.Column<int>(type: "int", nullable: false),
                    jugador_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    tutor_usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    aceptado_en = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_aceptacion_texto_legal", x => x.id);
                    table.ForeignKey(
                        name: "FK_aceptacion_texto_legal_jugador_jugador_id",
                        column: x => x.jugador_id,
                        principalTable: "jugador",
                        principalColumn: "id");
                    table.ForeignKey(
                        name: "FK_aceptacion_texto_legal_texto_legal_texto_legal_id",
                        column: x => x.texto_legal_id,
                        principalTable: "texto_legal",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "texto_legal_version",
                columns: table => new
                {
                    texto_legal_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    version = table.Column<int>(type: "int", nullable: false),
                    titulo = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: false),
                    contenido = table.Column<string>(type: "nvarchar(max)", maxLength: 300, nullable: false),
                    creado_por = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    creado_en = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_texto_legal_version", x => new { x.texto_legal_id, x.version });
                    table.ForeignKey(
                        name: "FK_texto_legal_version_texto_legal_texto_legal_id",
                        column: x => x.texto_legal_id,
                        principalTable: "texto_legal",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_aceptacion_texto_legal_jugador_id_texto_legal_id_version",
                table: "aceptacion_texto_legal",
                columns: new[] { "jugador_id", "texto_legal_id", "version" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_aceptacion_texto_legal_texto_legal_id",
                table: "aceptacion_texto_legal",
                column: "texto_legal_id");

            migrationBuilder.CreateIndex(
                name: "IX_texto_legal_organizacion_id_proceso_activo",
                table: "texto_legal",
                columns: new[] { "organizacion_id", "proceso", "activo" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "aceptacion_texto_legal");

            migrationBuilder.DropTable(
                name: "texto_legal_version");

            migrationBuilder.DropTable(
                name: "texto_legal");
        }
    }
}
