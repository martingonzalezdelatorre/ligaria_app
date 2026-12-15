using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Migrations.LigariaFriends
{
    /// <inheritdoc />
    public partial class Ligas : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "liga",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    grupo_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                    deporte = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    modalidad = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    estado = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    sets_para_ganar = table.Column<int>(type: "int", nullable: false),
                    puntos_victoria = table.Column<int>(type: "int", nullable: false),
                    creado_por = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()"),
                    updated_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_liga", x => x.id);
                    table.CheckConstraint("ck_liga_puntos", "[puntos_victoria] >= 0");
                    table.CheckConstraint("ck_liga_sets", "[sets_para_ganar] BETWEEN 1 AND 3");
                    table.ForeignKey(
                        name: "FK_liga_grupo_grupo_id",
                        column: x => x.grupo_id,
                        principalTable: "grupo",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_liga_usuario_creado_por",
                        column: x => x.creado_por,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "participante",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    liga_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(60)", maxLength: 60, nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_participante", x => x.id);
                    table.ForeignKey(
                        name: "FK_participante_liga_liga_id",
                        column: x => x.liga_id,
                        principalTable: "liga",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "participante_jugador",
                columns: table => new
                {
                    participante_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    liga_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_participante_jugador", x => new { x.participante_id, x.usuario_id });
                    table.ForeignKey(
                        name: "FK_participante_jugador_participante_participante_id",
                        column: x => x.participante_id,
                        principalTable: "participante",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_participante_jugador_usuario_usuario_id",
                        column: x => x.usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "partido",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    liga_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    ronda = table.Column<int>(type: "int", nullable: false),
                    local_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    visitante_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    fecha_hora = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                    lugar = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: true),
                    estado = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    ganador = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: true),
                    resultado_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()"),
                    updated_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_partido", x => x.id);
                    table.CheckConstraint("ck_partido_distintos", "[local_id] <> [visitante_id]");
                    table.CheckConstraint("ck_partido_ronda", "[ronda] >= 1");
                    table.ForeignKey(
                        name: "FK_partido_liga_liga_id",
                        column: x => x.liga_id,
                        principalTable: "liga",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_partido_participante_local_id",
                        column: x => x.local_id,
                        principalTable: "participante",
                        principalColumn: "id");
                    table.ForeignKey(
                        name: "FK_partido_participante_visitante_id",
                        column: x => x.visitante_id,
                        principalTable: "participante",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "resultado_puntos",
                columns: table => new
                {
                    partido_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    puntos = table.Column<string>(type: "nvarchar(800)", maxLength: 800, nullable: false),
                    puntos_local = table.Column<int>(type: "int", nullable: false),
                    puntos_visitante = table.Column<int>(type: "int", nullable: false),
                    registrado_por = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_resultado_puntos", x => x.partido_id);
                    table.ForeignKey(
                        name: "FK_resultado_puntos_partido_partido_id",
                        column: x => x.partido_id,
                        principalTable: "partido",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_resultado_puntos_usuario_registrado_por",
                        column: x => x.registrado_por,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "set_partido",
                columns: table => new
                {
                    partido_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    numero = table.Column<int>(type: "int", nullable: false),
                    juegos_local = table.Column<int>(type: "int", nullable: false),
                    juegos_visitante = table.Column<int>(type: "int", nullable: false),
                    tiebreak_local = table.Column<int>(type: "int", nullable: true),
                    tiebreak_visitante = table.Column<int>(type: "int", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_set_partido", x => new { x.partido_id, x.numero });
                    table.CheckConstraint("ck_set_numero", "[numero] BETWEEN 1 AND 5");
                    table.ForeignKey(
                        name: "FK_set_partido_partido_partido_id",
                        column: x => x.partido_id,
                        principalTable: "partido",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_liga_creado_por",
                table: "liga",
                column: "creado_por");

            migrationBuilder.CreateIndex(
                name: "IX_liga_grupo_id",
                table: "liga",
                column: "grupo_id");

            migrationBuilder.CreateIndex(
                name: "IX_participante_liga_id_nombre",
                table: "participante",
                columns: new[] { "liga_id", "nombre" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_participante_jugador_liga_id_usuario_id",
                table: "participante_jugador",
                columns: new[] { "liga_id", "usuario_id" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_participante_jugador_usuario_id",
                table: "participante_jugador",
                column: "usuario_id");

            migrationBuilder.CreateIndex(
                name: "IX_partido_liga_id",
                table: "partido",
                column: "liga_id");

            migrationBuilder.CreateIndex(
                name: "IX_partido_local_id",
                table: "partido",
                column: "local_id");

            migrationBuilder.CreateIndex(
                name: "IX_partido_visitante_id",
                table: "partido",
                column: "visitante_id");

            migrationBuilder.CreateIndex(
                name: "IX_resultado_puntos_registrado_por",
                table: "resultado_puntos",
                column: "registrado_por");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "participante_jugador");

            migrationBuilder.DropTable(
                name: "resultado_puntos");

            migrationBuilder.DropTable(
                name: "set_partido");

            migrationBuilder.DropTable(
                name: "partido");

            migrationBuilder.DropTable(
                name: "participante");

            migrationBuilder.DropTable(
                name: "liga");
        }
    }
}
