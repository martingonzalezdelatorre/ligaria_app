using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Migrations.LigariaFriends
{
    /// <inheritdoc />
    public partial class Clubes : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTimeOffset>(
                name: "fin",
                table: "reserva",
                type: "datetimeoffset",
                nullable: false,
                defaultValue: new DateTimeOffset(new DateTime(1, 1, 1, 0, 0, 0, 0, DateTimeKind.Unspecified), new TimeSpan(0, 0, 0, 0, 0)));

            migrationBuilder.AddColumn<string>(
                name: "nombre_cliente",
                table: "reserva",
                type: "nvarchar(120)",
                maxLength: 120,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "origen",
                table: "reserva",
                type: "nvarchar(30)",
                maxLength: 30,
                nullable: false,
                defaultValue: "APP");

            migrationBuilder.AddColumn<decimal>(
                name: "precio",
                table: "reserva",
                type: "decimal(10,2)",
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<bool>(
                name: "activa",
                table: "pista",
                type: "bit",
                nullable: false,
                defaultValue: true);

            migrationBuilder.AddColumn<int>(
                name: "duracion_min",
                table: "pista",
                type: "int",
                nullable: false,
                defaultValue: 60);

            migrationBuilder.AddColumn<double>(
                name: "latitud",
                table: "pista",
                type: "float",
                nullable: true);

            migrationBuilder.AddColumn<double>(
                name: "longitud",
                table: "pista",
                type: "float",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "direccion",
                table: "comercio",
                type: "nvarchar(250)",
                maxLength: 250,
                nullable: true);

            migrationBuilder.AddColumn<double>(
                name: "latitud",
                table: "comercio",
                type: "float",
                nullable: true);

            migrationBuilder.AddColumn<double>(
                name: "longitud",
                table: "comercio",
                type: "float",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "telefono",
                table: "comercio",
                type: "nvarchar(30)",
                maxLength: 30,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "zona_horaria",
                table: "comercio",
                type: "nvarchar(60)",
                maxLength: 60,
                nullable: false,
                defaultValue: "Europe/Madrid");

            migrationBuilder.CreateTable(
                name: "excepcion_pista",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    pista_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    fecha = table.Column<DateOnly>(type: "date", nullable: false),
                    desde_min = table.Column<int>(type: "int", nullable: false),
                    hasta_min = table.Column<int>(type: "int", nullable: false),
                    disponible = table.Column<bool>(type: "bit", nullable: false),
                    precio_hora = table.Column<decimal>(type: "decimal(10,2)", nullable: true),
                    motivo = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_excepcion_pista", x => x.id);
                    table.CheckConstraint("ck_excepcion_horas", "[desde_min] >= 0 AND [hasta_min] <= 1440 AND [desde_min] < [hasta_min]");
                    table.ForeignKey(
                        name: "FK_excepcion_pista_pista_pista_id",
                        column: x => x.pista_id,
                        principalTable: "pista",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "franja_pista",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    pista_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    dia_semana = table.Column<int>(type: "int", nullable: false),
                    desde_min = table.Column<int>(type: "int", nullable: false),
                    hasta_min = table.Column<int>(type: "int", nullable: false),
                    precio_hora = table.Column<decimal>(type: "decimal(10,2)", nullable: false),
                    disponible = table.Column<bool>(type: "bit", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_franja_pista", x => x.id);
                    table.CheckConstraint("ck_franja_horas", "[dia_semana] BETWEEN 1 AND 7 AND [desde_min] >= 0 AND [hasta_min] <= 1440 AND [desde_min] < [hasta_min]");
                    table.ForeignKey(
                        name: "FK_franja_pista_pista_pista_id",
                        column: x => x.pista_id,
                        principalTable: "pista",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "reserva_bloque",
                columns: table => new
                {
                    pista_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    inicio = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false),
                    reserva_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_reserva_bloque", x => new { x.pista_id, x.inicio });
                    table.ForeignKey(
                        name: "FK_reserva_bloque_reserva_reserva_id",
                        column: x => x.reserva_id,
                        principalTable: "reserva",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.AddCheckConstraint(
                name: "ck_reserva_precio",
                table: "reserva",
                sql: "[precio] >= 0");

            migrationBuilder.AddCheckConstraint(
                name: "ck_pista_duracion",
                table: "pista",
                sql: "[duracion_min] IN (60, 90)");

            migrationBuilder.CreateIndex(
                name: "IX_excepcion_pista_pista_id_fecha",
                table: "excepcion_pista",
                columns: new[] { "pista_id", "fecha" });

            migrationBuilder.CreateIndex(
                name: "IX_franja_pista_pista_id_dia_semana",
                table: "franja_pista",
                columns: new[] { "pista_id", "dia_semana" });

            migrationBuilder.CreateIndex(
                name: "IX_reserva_bloque_reserva_id",
                table: "reserva_bloque",
                column: "reserva_id");

            // Las reservas anteriores duraban una hora al precio de la pista.
            migrationBuilder.Sql("UPDATE r SET fin = DATEADD(hour, 1, r.inicio), precio = p.precio_hora FROM reserva r JOIN pista p ON p.id = r.pista_id;");
            migrationBuilder.Sql("INSERT INTO reserva_bloque (pista_id, inicio, reserva_id) SELECT pista_id, inicio, id FROM reserva UNION ALL SELECT pista_id, DATEADD(minute, 30, inicio), id FROM reserva;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "excepcion_pista");

            migrationBuilder.DropTable(
                name: "franja_pista");

            migrationBuilder.DropTable(
                name: "reserva_bloque");

            migrationBuilder.DropCheckConstraint(
                name: "ck_reserva_precio",
                table: "reserva");

            migrationBuilder.DropCheckConstraint(
                name: "ck_pista_duracion",
                table: "pista");

            migrationBuilder.DropColumn(
                name: "fin",
                table: "reserva");

            migrationBuilder.DropColumn(
                name: "nombre_cliente",
                table: "reserva");

            migrationBuilder.DropColumn(
                name: "origen",
                table: "reserva");

            migrationBuilder.DropColumn(
                name: "precio",
                table: "reserva");

            migrationBuilder.DropColumn(
                name: "activa",
                table: "pista");

            migrationBuilder.DropColumn(
                name: "duracion_min",
                table: "pista");

            migrationBuilder.DropColumn(
                name: "latitud",
                table: "pista");

            migrationBuilder.DropColumn(
                name: "longitud",
                table: "pista");

            migrationBuilder.DropColumn(
                name: "direccion",
                table: "comercio");

            migrationBuilder.DropColumn(
                name: "latitud",
                table: "comercio");

            migrationBuilder.DropColumn(
                name: "longitud",
                table: "comercio");

            migrationBuilder.DropColumn(
                name: "telefono",
                table: "comercio");

            migrationBuilder.DropColumn(
                name: "zona_horaria",
                table: "comercio");
        }
    }
}
