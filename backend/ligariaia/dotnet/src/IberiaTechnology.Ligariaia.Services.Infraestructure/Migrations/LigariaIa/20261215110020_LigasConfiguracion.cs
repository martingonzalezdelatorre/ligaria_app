using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Migrations.LigariaIa
{
    /// <inheritdoc />
    public partial class LigasConfiguracion : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<Guid>(
                name: "competicion_id",
                table: "invitacion",
                type: "uniqueidentifier",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "invitada",
                table: "competicion_org",
                type: "bit",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<string>(
                name: "categoria_equipo",
                table: "competicion",
                type: "nvarchar(20)",
                maxLength: 20,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "desempate",
                table: "competicion",
                type: "nvarchar(80)",
                maxLength: 80,
                nullable: false,
                defaultValue: "DIF_PARTIDOS,DIF_SETS,DIF_JUEGOS");

            migrationBuilder.AddColumn<short>(
                name: "juegos_por_set",
                table: "competicion",
                type: "smallint",
                nullable: true);

            migrationBuilder.AddColumn<short>(
                name: "puntos_derrota",
                table: "competicion",
                type: "smallint",
                nullable: false,
                defaultValue: (short)0);

            migrationBuilder.AddColumn<short>(
                name: "puntos_empate",
                table: "competicion",
                type: "smallint",
                nullable: false,
                defaultValue: (short)1);

            migrationBuilder.AddColumn<short>(
                name: "puntos_victoria",
                table: "competicion",
                type: "smallint",
                nullable: false,
                defaultValue: (short)3);

            migrationBuilder.AddColumn<short>(
                name: "sets_por_partido",
                table: "competicion",
                type: "smallint",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "super_tiebreak",
                table: "competicion",
                type: "bit",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<string>(
                name: "visibilidad",
                table: "competicion",
                type: "nvarchar(30)",
                maxLength: 30,
                nullable: false,
                defaultValue: "PUBLICA");

            migrationBuilder.CreateIndex(
                name: "IX_invitacion_competicion_id",
                table: "invitacion",
                column: "competicion_id");

            migrationBuilder.AddForeignKey(
                name: "FK_invitacion_competicion_competicion_id",
                table: "invitacion",
                column: "competicion_id",
                principalTable: "competicion",
                principalColumn: "id");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_invitacion_competicion_competicion_id",
                table: "invitacion");

            migrationBuilder.DropIndex(
                name: "IX_invitacion_competicion_id",
                table: "invitacion");

            migrationBuilder.DropColumn(
                name: "competicion_id",
                table: "invitacion");

            migrationBuilder.DropColumn(
                name: "invitada",
                table: "competicion_org");

            migrationBuilder.DropColumn(
                name: "categoria_equipo",
                table: "competicion");

            migrationBuilder.DropColumn(
                name: "desempate",
                table: "competicion");

            migrationBuilder.DropColumn(
                name: "juegos_por_set",
                table: "competicion");

            migrationBuilder.DropColumn(
                name: "puntos_derrota",
                table: "competicion");

            migrationBuilder.DropColumn(
                name: "puntos_empate",
                table: "competicion");

            migrationBuilder.DropColumn(
                name: "puntos_victoria",
                table: "competicion");

            migrationBuilder.DropColumn(
                name: "sets_por_partido",
                table: "competicion");

            migrationBuilder.DropColumn(
                name: "super_tiebreak",
                table: "competicion");

            migrationBuilder.DropColumn(
                name: "visibilidad",
                table: "competicion");
        }
    }
}
