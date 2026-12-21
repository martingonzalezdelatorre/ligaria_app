using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Migrations.LigariaFriends
{
    /// <inheritdoc />
    public partial class VerificacionCorreo : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "email_verificado",
                table: "usuario",
                type: "bit",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<DateTimeOffset>(
                name: "verificacion_expira_en",
                table: "usuario",
                type: "datetimeoffset",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "verificacion_token_hash",
                table: "usuario",
                type: "nvarchar(64)",
                maxLength: 64,
                nullable: true);

            // Las cuentas anteriores a la verificación siguen pudiendo entrar.
            migrationBuilder.Sql("UPDATE usuario SET email_verificado = 1;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "email_verificado",
                table: "usuario");

            migrationBuilder.DropColumn(
                name: "verificacion_expira_en",
                table: "usuario");

            migrationBuilder.DropColumn(
                name: "verificacion_token_hash",
                table: "usuario");
        }
    }
}
