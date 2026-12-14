using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Migrations.LigariaFriends
{
    /// <inheritdoc />
    public partial class RecuperacionPassword : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTimeOffset>(
                name: "reset_expira_en",
                table: "usuario",
                type: "datetimeoffset",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "reset_token_hash",
                table: "usuario",
                type: "nvarchar(64)",
                maxLength: 64,
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "reset_expira_en",
                table: "usuario");

            migrationBuilder.DropColumn(
                name: "reset_token_hash",
                table: "usuario");
        }
    }
}
