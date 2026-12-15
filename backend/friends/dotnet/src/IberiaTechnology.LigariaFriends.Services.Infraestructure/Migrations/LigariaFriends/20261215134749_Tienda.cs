using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Migrations.LigariaFriends
{
    /// <inheritdoc />
    public partial class Tienda : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "pista",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    comercio_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: false),
                    deporte = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    cubierta = table.Column<bool>(type: "bit", nullable: false),
                    precio_hora = table.Column<decimal>(type: "decimal(10,2)", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_pista", x => x.id);
                    table.CheckConstraint("ck_pista_precio", "[precio_hora] >= 0");
                    table.ForeignKey(
                        name: "FK_pista_comercio_comercio_id",
                        column: x => x.comercio_id,
                        principalTable: "comercio",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "producto",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    comercio_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(160)", maxLength: 160, nullable: false),
                    categoria = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: true),
                    descripcion = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: true),
                    precio = table.Column<decimal>(type: "decimal(10,2)", nullable: false),
                    imagen_url = table.Column<string>(type: "nvarchar(500)", maxLength: 500, nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_producto", x => x.id);
                    table.CheckConstraint("ck_producto_precio", "[precio] >= 0");
                    table.ForeignKey(
                        name: "FK_producto_comercio_comercio_id",
                        column: x => x.comercio_id,
                        principalTable: "comercio",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "reserva",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    pista_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    inicio = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_reserva", x => x.id);
                    table.ForeignKey(
                        name: "FK_reserva_pista_pista_id",
                        column: x => x.pista_id,
                        principalTable: "pista",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_reserva_usuario_usuario_id",
                        column: x => x.usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "pedido",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    comercio_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    producto_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    producto_nombre = table.Column<string>(type: "nvarchar(160)", maxLength: 160, nullable: false),
                    cantidad = table.Column<int>(type: "int", nullable: false),
                    precio_unitario = table.Column<decimal>(type: "decimal(10,2)", nullable: false),
                    nota = table.Column<string>(type: "nvarchar(500)", maxLength: 500, nullable: true),
                    estado = table.Column<int>(type: "int", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()"),
                    updated_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_pedido", x => x.id);
                    table.CheckConstraint("ck_pedido_cantidad", "[cantidad] BETWEEN 1 AND 99");
                    table.CheckConstraint("ck_pedido_precio", "[precio_unitario] >= 0");
                    table.ForeignKey(
                        name: "FK_pedido_comercio_comercio_id",
                        column: x => x.comercio_id,
                        principalTable: "comercio",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_pedido_producto_producto_id",
                        column: x => x.producto_id,
                        principalTable: "producto",
                        principalColumn: "id");
                    table.ForeignKey(
                        name: "FK_pedido_usuario_usuario_id",
                        column: x => x.usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateIndex(
                name: "IX_pedido_comercio_id_created_at",
                table: "pedido",
                columns: new[] { "comercio_id", "created_at" });

            migrationBuilder.CreateIndex(
                name: "IX_pedido_producto_id",
                table: "pedido",
                column: "producto_id");

            migrationBuilder.CreateIndex(
                name: "IX_pedido_usuario_id_created_at",
                table: "pedido",
                columns: new[] { "usuario_id", "created_at" });

            migrationBuilder.CreateIndex(
                name: "IX_pista_comercio_id",
                table: "pista",
                column: "comercio_id");

            migrationBuilder.CreateIndex(
                name: "IX_producto_comercio_id",
                table: "producto",
                column: "comercio_id");

            migrationBuilder.CreateIndex(
                name: "IX_reserva_pista_id_inicio",
                table: "reserva",
                columns: new[] { "pista_id", "inicio" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_reserva_usuario_id_inicio",
                table: "reserva",
                columns: new[] { "usuario_id", "inicio" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "pedido");

            migrationBuilder.DropTable(
                name: "reserva");

            migrationBuilder.DropTable(
                name: "producto");

            migrationBuilder.DropTable(
                name: "pista");
        }
    }
}
