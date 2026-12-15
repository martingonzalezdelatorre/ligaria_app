using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Migrations.LigariaFriends
{
    /// <inheritdoc />
    public partial class GruposSocial : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "contacto",
                columns: table => new
                {
                    usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    contacto_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_contacto", x => new { x.usuario_id, x.contacto_id });
                    table.CheckConstraint("ck_contacto_distinto", "[usuario_id] <> [contacto_id]");
                    table.ForeignKey(
                        name: "FK_contacto_usuario_contacto_id",
                        column: x => x.contacto_id,
                        principalTable: "usuario",
                        principalColumn: "id");
                    table.ForeignKey(
                        name: "FK_contacto_usuario_usuario_id",
                        column: x => x.usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "mensaje",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    de = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    para = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    texto = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()"),
                    leido_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_mensaje", x => x.id);
                    table.CheckConstraint("ck_mensaje_distinto", "[de] <> [para]");
                    table.ForeignKey(
                        name: "FK_mensaje_usuario_de",
                        column: x => x.de,
                        principalTable: "usuario",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_mensaje_usuario_para",
                        column: x => x.para,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateIndex(
                name: "IX_contacto_contacto_id",
                table: "contacto",
                column: "contacto_id");

            migrationBuilder.CreateIndex(
                name: "IX_mensaje_de_created_at",
                table: "mensaje",
                columns: new[] { "de", "created_at" });

            migrationBuilder.CreateIndex(
                name: "IX_mensaje_para_created_at",
                table: "mensaje",
                columns: new[] { "para", "created_at" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "contacto");

            migrationBuilder.DropTable(
                name: "mensaje");
        }
    }
}
