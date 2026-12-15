using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Migrations.LigariaFriends
{
    /// <inheritdoc />
    public partial class InitialCreate : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "usuario",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    email = table.Column<string>(type: "nvarchar(254)", maxLength: 254, nullable: false),
                    tipo_cuenta = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false, defaultValue: "JUGADOR"),
                    nombre = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: true),
                    apellidos = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: true),
                    apodo = table.Column<string>(type: "nvarchar(60)", maxLength: 60, nullable: true),
                    avatar_url = table.Column<string>(type: "nvarchar(500)", maxLength: 500, nullable: true),
                    mano_dominante = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: true),
                    nivel = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: true),
                    telefono = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: true),
                    telefono_visible = table.Column<bool>(type: "bit", nullable: false),
                    buscable = table.Column<bool>(type: "bit", nullable: false, defaultValue: true),
                    localidad = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: true),
                    provincia = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: true),
                    ranking_global = table.Column<bool>(type: "bit", nullable: false),
                    ranking_provincia = table.Column<bool>(type: "bit", nullable: false),
                    ranking_localidad = table.Column<bool>(type: "bit", nullable: false),
                    notificaciones = table.Column<bool>(type: "bit", nullable: false, defaultValue: true),
                    password_hash = table.Column<string>(type: "nvarchar(500)", maxLength: 500, nullable: true),
                    intentos_fallidos = table.Column<int>(type: "int", nullable: false, defaultValue: 0),
                    bloqueado_hasta = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                    ultimo_acceso = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                    reset_token_hash = table.Column<string>(type: "nvarchar(64)", maxLength: 64, nullable: true),
                    reset_expira_en = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                    activo = table.Column<bool>(type: "bit", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()"),
                    updated_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_usuario", x => x.id);
                });

            migrationBuilder.CreateTable(
                name: "comercio",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    nombre = table.Column<string>(type: "nvarchar(160)", maxLength: 160, nullable: false),
                    tipo = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    descripcion = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: true),
                    ciudad = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: true),
                    owner_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()"),
                    updated_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_comercio", x => x.id);
                    table.ForeignKey(
                        name: "FK_comercio_usuario_owner_id",
                        column: x => x.owner_id,
                        principalTable: "usuario",
                        principalColumn: "id",
                        onDelete: ReferentialAction.SetNull);
                });

            migrationBuilder.CreateTable(
                name: "grupo",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    nombre = table.Column<string>(type: "nvarchar(60)", maxLength: 60, nullable: false),
                    descripcion = table.Column<string>(type: "nvarchar(500)", maxLength: 500, nullable: true),
                    codigo_invitacion = table.Column<string>(type: "nvarchar(10)", maxLength: 10, nullable: false),
                    creado_por = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_grupo", x => x.id);
                    table.ForeignKey(
                        name: "FK_grupo_usuario_creado_por",
                        column: x => x.creado_por,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "grupo_miembro",
                columns: table => new
                {
                    grupo_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    rol = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    alias = table.Column<string>(type: "nvarchar(60)", maxLength: 60, nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_grupo_miembro", x => new { x.grupo_id, x.usuario_id });
                    table.ForeignKey(
                        name: "FK_grupo_miembro_grupo_grupo_id",
                        column: x => x.grupo_id,
                        principalTable: "grupo",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_grupo_miembro_usuario_usuario_id",
                        column: x => x.usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_comercio_owner_id",
                table: "comercio",
                column: "owner_id");

            migrationBuilder.CreateIndex(
                name: "IX_comercio_tipo",
                table: "comercio",
                column: "tipo");

            migrationBuilder.CreateIndex(
                name: "IX_grupo_codigo_invitacion",
                table: "grupo",
                column: "codigo_invitacion",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_grupo_creado_por",
                table: "grupo",
                column: "creado_por");

            migrationBuilder.CreateIndex(
                name: "IX_grupo_miembro_usuario_id",
                table: "grupo_miembro",
                column: "usuario_id");

            migrationBuilder.CreateIndex(
                name: "IX_usuario_email",
                table: "usuario",
                column: "email",
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "comercio");

            migrationBuilder.DropTable(
                name: "grupo_miembro");

            migrationBuilder.DropTable(
                name: "grupo");

            migrationBuilder.DropTable(
                name: "usuario");
        }
    }
}
