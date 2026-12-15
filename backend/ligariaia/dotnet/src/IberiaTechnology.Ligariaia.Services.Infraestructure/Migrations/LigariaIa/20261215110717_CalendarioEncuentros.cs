using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Migrations.LigariaIa
{
    /// <inheritdoc />
    public partial class CalendarioEncuentros : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_jornada_categoria_id_numero",
                table: "jornada");

            migrationBuilder.AddColumn<string>(
                name: "fase",
                table: "jornada",
                type: "nvarchar(30)",
                maxLength: 30,
                nullable: false,
                defaultValue: "LIGA");

            migrationBuilder.AddColumn<short>(
                name: "grupo",
                table: "jornada",
                type: "smallint",
                nullable: true);

            migrationBuilder.AddColumn<short>(
                name: "llaves",
                table: "jornada",
                type: "smallint",
                nullable: true);

            migrationBuilder.AddColumn<short>(
                name: "grupo",
                table: "inscripcion",
                type: "smallint",
                nullable: true);

            migrationBuilder.AlterColumn<Guid>(
                name: "visitante_inscripcion_id",
                table: "encuentro",
                type: "uniqueidentifier",
                nullable: true,
                oldClrType: typeof(Guid),
                oldType: "uniqueidentifier");

            migrationBuilder.AddColumn<short>(
                name: "llave",
                table: "encuentro",
                type: "smallint",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "pista_texto",
                table: "encuentro",
                type: "nvarchar(60)",
                maxLength: 60,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "sede",
                table: "encuentro",
                type: "nvarchar(120)",
                maxLength: 120,
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_jornada_categoria_id_fase_grupo_numero",
                table: "jornada",
                columns: new[] { "categoria_id", "fase", "grupo", "numero" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_jornada_categoria_id_fase_grupo_numero",
                table: "jornada");

            migrationBuilder.DropColumn(
                name: "fase",
                table: "jornada");

            migrationBuilder.DropColumn(
                name: "grupo",
                table: "jornada");

            migrationBuilder.DropColumn(
                name: "llaves",
                table: "jornada");

            migrationBuilder.DropColumn(
                name: "grupo",
                table: "inscripcion");

            migrationBuilder.DropColumn(
                name: "llave",
                table: "encuentro");

            migrationBuilder.DropColumn(
                name: "pista_texto",
                table: "encuentro");

            migrationBuilder.DropColumn(
                name: "sede",
                table: "encuentro");

            migrationBuilder.AlterColumn<Guid>(
                name: "visitante_inscripcion_id",
                table: "encuentro",
                type: "uniqueidentifier",
                nullable: false,
                defaultValue: new Guid("00000000-0000-0000-0000-000000000000"),
                oldClrType: typeof(Guid),
                oldType: "uniqueidentifier",
                oldNullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_jornada_categoria_id_numero",
                table: "jornada",
                columns: new[] { "categoria_id", "numero" },
                unique: true);
        }
    }
}
