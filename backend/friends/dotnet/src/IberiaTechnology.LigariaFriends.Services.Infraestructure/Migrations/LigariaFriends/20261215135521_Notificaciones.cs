using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Migrations.LigariaFriends
{
    /// <inheritdoc />
    public partial class Notificaciones : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "notificacion",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    tipo = table.Column<string>(type: "nvarchar(60)", maxLength: 60, nullable: false),
                    titulo = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: false),
                    cuerpo = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: false),
                    datos = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: false),
                    leida_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                    email_estado = table.Column<string>(type: "nvarchar(12)", maxLength: 12, nullable: false, defaultValue: "PENDIENTE"),
                    email_intentos = table.Column<short>(type: "smallint", nullable: false),
                    email_enviado_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_notificacion", x => x.id);
                    table.CheckConstraint("ck_notificacion_email_estado", "[email_estado] IN ('PENDIENTE', 'ENVIADO', 'ERROR', 'OMITIDO')");
                    table.ForeignKey(
                        name: "FK_notificacion_usuario_usuario_id",
                        column: x => x.usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "notificacion_preferencia",
                columns: table => new
                {
                    usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    tipo = table.Column<string>(type: "nvarchar(60)", maxLength: 60, nullable: false),
                    app = table.Column<bool>(type: "bit", nullable: false),
                    email = table.Column<bool>(type: "bit", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_notificacion_preferencia", x => new { x.usuario_id, x.tipo });
                    table.ForeignKey(
                        name: "FK_notificacion_preferencia_usuario_usuario_id",
                        column: x => x.usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_notificacion_usuario_id_created_at",
                table: "notificacion",
                columns: new[] { "usuario_id", "created_at" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "notificacion");

            migrationBuilder.DropTable(
                name: "notificacion_preferencia");
        }
    }
}
