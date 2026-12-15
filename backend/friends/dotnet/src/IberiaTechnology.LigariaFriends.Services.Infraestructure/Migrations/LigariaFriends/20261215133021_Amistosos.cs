using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Migrations.LigariaFriends
{
    /// <inheritdoc />
    public partial class Amistosos : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "amistoso",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    grupo_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    deporte = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    sets_para_ganar = table.Column<int>(type: "int", nullable: false),
                    fecha_hora = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                    lugar = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: true),
                    estado = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    ganador = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: true),
                    creado_por = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    resultado_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()"),
                    updated_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_amistoso", x => x.id);
                    table.CheckConstraint("ck_amistoso_sets", "[sets_para_ganar] BETWEEN 1 AND 3");
                    table.ForeignKey(
                        name: "FK_amistoso_grupo_grupo_id",
                        column: x => x.grupo_id,
                        principalTable: "grupo",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_amistoso_usuario_creado_por",
                        column: x => x.creado_por,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "amistoso_jugador",
                columns: table => new
                {
                    amistoso_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    lado = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_amistoso_jugador", x => new { x.amistoso_id, x.usuario_id });
                    table.ForeignKey(
                        name: "FK_amistoso_jugador_amistoso_amistoso_id",
                        column: x => x.amistoso_id,
                        principalTable: "amistoso",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_amistoso_jugador_usuario_usuario_id",
                        column: x => x.usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "borrado_autorizacion",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    amistoso_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    partido_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_borrado_autorizacion", x => x.id);
                    table.CheckConstraint("ck_borrado_uno", "([amistoso_id] IS NULL AND [partido_id] IS NOT NULL) OR ([amistoso_id] IS NOT NULL AND [partido_id] IS NULL)");
                    table.ForeignKey(
                        name: "FK_borrado_autorizacion_amistoso_amistoso_id",
                        column: x => x.amistoso_id,
                        principalTable: "amistoso",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_borrado_autorizacion_partido_partido_id",
                        column: x => x.partido_id,
                        principalTable: "partido",
                        principalColumn: "id");
                    table.ForeignKey(
                        name: "FK_borrado_autorizacion_usuario_usuario_id",
                        column: x => x.usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "marcador_vivo",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    grupo_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    amistoso_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    partido_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    estado = table.Column<string>(type: "nvarchar(4000)", maxLength: 4000, nullable: false),
                    actualizado_por = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    updated_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_marcador_vivo", x => x.id);
                    table.CheckConstraint("ck_marcador_uno", "([amistoso_id] IS NULL AND [partido_id] IS NOT NULL) OR ([amistoso_id] IS NOT NULL AND [partido_id] IS NULL)");
                    table.ForeignKey(
                        name: "FK_marcador_vivo_amistoso_amistoso_id",
                        column: x => x.amistoso_id,
                        principalTable: "amistoso",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_marcador_vivo_grupo_grupo_id",
                        column: x => x.grupo_id,
                        principalTable: "grupo",
                        principalColumn: "id");
                    table.ForeignKey(
                        name: "FK_marcador_vivo_partido_partido_id",
                        column: x => x.partido_id,
                        principalTable: "partido",
                        principalColumn: "id");
                    table.ForeignKey(
                        name: "FK_marcador_vivo_usuario_actualizado_por",
                        column: x => x.actualizado_por,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "resultado_confirmacion",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    amistoso_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    partido_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_resultado_confirmacion", x => x.id);
                    table.CheckConstraint("ck_res_conf_uno", "([amistoso_id] IS NULL AND [partido_id] IS NOT NULL) OR ([amistoso_id] IS NOT NULL AND [partido_id] IS NULL)");
                    table.ForeignKey(
                        name: "FK_resultado_confirmacion_amistoso_amistoso_id",
                        column: x => x.amistoso_id,
                        principalTable: "amistoso",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_resultado_confirmacion_partido_partido_id",
                        column: x => x.partido_id,
                        principalTable: "partido",
                        principalColumn: "id");
                    table.ForeignKey(
                        name: "FK_resultado_confirmacion_usuario_usuario_id",
                        column: x => x.usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "resultado_puntos_amistoso",
                columns: table => new
                {
                    amistoso_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    puntos = table.Column<string>(type: "nvarchar(800)", maxLength: 800, nullable: false),
                    puntos_local = table.Column<int>(type: "int", nullable: false),
                    puntos_visitante = table.Column<int>(type: "int", nullable: false),
                    registrado_por = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_resultado_puntos_amistoso", x => x.amistoso_id);
                    table.ForeignKey(
                        name: "FK_resultado_puntos_amistoso_amistoso_amistoso_id",
                        column: x => x.amistoso_id,
                        principalTable: "amistoso",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_resultado_puntos_amistoso_usuario_registrado_por",
                        column: x => x.registrado_por,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "set_amistoso",
                columns: table => new
                {
                    amistoso_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    numero = table.Column<int>(type: "int", nullable: false),
                    juegos_local = table.Column<int>(type: "int", nullable: false),
                    juegos_visitante = table.Column<int>(type: "int", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_set_amistoso", x => new { x.amistoso_id, x.numero });
                    table.CheckConstraint("ck_set_amistoso_numero", "[numero] BETWEEN 1 AND 5");
                    table.ForeignKey(
                        name: "FK_set_amistoso_amistoso_amistoso_id",
                        column: x => x.amistoso_id,
                        principalTable: "amistoso",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_amistoso_creado_por",
                table: "amistoso",
                column: "creado_por");

            migrationBuilder.CreateIndex(
                name: "IX_amistoso_grupo_id",
                table: "amistoso",
                column: "grupo_id");

            migrationBuilder.CreateIndex(
                name: "IX_amistoso_jugador_usuario_id",
                table: "amistoso_jugador",
                column: "usuario_id");

            migrationBuilder.CreateIndex(
                name: "IX_borrado_autorizacion_amistoso_id_usuario_id",
                table: "borrado_autorizacion",
                columns: new[] { "amistoso_id", "usuario_id" },
                unique: true,
                filter: "[amistoso_id] IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_borrado_autorizacion_partido_id_usuario_id",
                table: "borrado_autorizacion",
                columns: new[] { "partido_id", "usuario_id" },
                unique: true,
                filter: "[partido_id] IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_borrado_autorizacion_usuario_id",
                table: "borrado_autorizacion",
                column: "usuario_id");

            migrationBuilder.CreateIndex(
                name: "IX_marcador_vivo_actualizado_por",
                table: "marcador_vivo",
                column: "actualizado_por");

            migrationBuilder.CreateIndex(
                name: "IX_marcador_vivo_amistoso_id",
                table: "marcador_vivo",
                column: "amistoso_id",
                unique: true,
                filter: "[amistoso_id] IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_marcador_vivo_grupo_id",
                table: "marcador_vivo",
                column: "grupo_id");

            migrationBuilder.CreateIndex(
                name: "IX_marcador_vivo_partido_id",
                table: "marcador_vivo",
                column: "partido_id",
                unique: true,
                filter: "[partido_id] IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_resultado_confirmacion_amistoso_id_usuario_id",
                table: "resultado_confirmacion",
                columns: new[] { "amistoso_id", "usuario_id" },
                unique: true,
                filter: "[amistoso_id] IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_resultado_confirmacion_partido_id_usuario_id",
                table: "resultado_confirmacion",
                columns: new[] { "partido_id", "usuario_id" },
                unique: true,
                filter: "[partido_id] IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_resultado_confirmacion_usuario_id",
                table: "resultado_confirmacion",
                column: "usuario_id");

            migrationBuilder.CreateIndex(
                name: "IX_resultado_puntos_amistoso_registrado_por",
                table: "resultado_puntos_amistoso",
                column: "registrado_por");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "amistoso_jugador");

            migrationBuilder.DropTable(
                name: "borrado_autorizacion");

            migrationBuilder.DropTable(
                name: "marcador_vivo");

            migrationBuilder.DropTable(
                name: "resultado_confirmacion");

            migrationBuilder.DropTable(
                name: "resultado_puntos_amistoso");

            migrationBuilder.DropTable(
                name: "set_amistoso");

            migrationBuilder.DropTable(
                name: "amistoso");
        }
    }
}
