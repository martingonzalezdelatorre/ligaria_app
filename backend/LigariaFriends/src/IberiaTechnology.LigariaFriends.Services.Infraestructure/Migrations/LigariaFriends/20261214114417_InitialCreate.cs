using System;
using IberiaTechnology.LigariaFriends.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

#pragma warning disable CA1814 // Prefer jagged arrays over multidimensional

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Migrations.LigariaFriends
{
    /// <inheritdoc />
    public partial class InitialCreate : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "organizacion",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    tipo = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: false),
                    ciudad = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: true),
                    activa = table.Column<bool>(type: "bit", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_organizacion", x => x.id);
                });

            migrationBuilder.CreateTable(
                name: "permiso",
                columns: table => new
                {
                    id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    codigo = table.Column<string>(type: "nvarchar(100)", maxLength: 100, nullable: false),
                    descripcion = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_permiso", x => x.id);
                });

            migrationBuilder.CreateTable(
                name: "rol",
                columns: table => new
                {
                    id = table.Column<short>(type: "smallint", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    codigo = table.Column<string>(type: "nvarchar(50)", maxLength: 50, nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_rol", x => x.id);
                });

            migrationBuilder.CreateTable(
                name: "usuario",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    email = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: true),
                    apellidos = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: true),
                    telefono = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: true),
                    activo = table.Column<bool>(type: "bit", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()"),
                    updated_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_usuario", x => x.id);
                });

            migrationBuilder.CreateTable(
                name: "equipo",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    organizacion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: false),
                    tipo = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false, defaultValue: "EQUIPO"),
                    deporte = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_equipo", x => x.id);
                    table.ForeignKey(
                        name: "FK_equipo_organizacion_organizacion_id",
                        column: x => x.organizacion_id,
                        principalTable: "organizacion",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "sede",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    organizacion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: false),
                    direccion = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_sede", x => x.id);
                    table.ForeignKey(
                        name: "FK_sede_organizacion_organizacion_id",
                        column: x => x.organizacion_id,
                        principalTable: "organizacion",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "rol_permiso",
                columns: table => new
                {
                    rol_id = table.Column<short>(type: "smallint", nullable: false),
                    permiso_id = table.Column<int>(type: "int", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_rol_permiso", x => new { x.rol_id, x.permiso_id });
                    table.ForeignKey(
                        name: "FK_rol_permiso_permiso_permiso_id",
                        column: x => x.permiso_id,
                        principalTable: "permiso",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_rol_permiso_rol_rol_id",
                        column: x => x.rol_id,
                        principalTable: "rol",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "competicion",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    organizacion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    organizador_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: false),
                    tipo = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    deporte = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    formato = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false, defaultValue: "LIGA"),
                    estado = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false, defaultValue: "BORRADOR"),
                    fecha_inicio = table.Column<DateOnly>(type: "date", nullable: true),
                    fecha_fin = table.Column<DateOnly>(type: "date", nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()"),
                    updated_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_competicion", x => x.id);
                    table.CheckConstraint("ck_competicion_fechas", "[fecha_fin] IS NULL OR [fecha_inicio] IS NULL OR [fecha_fin] >= [fecha_inicio]");
                    table.ForeignKey(
                        name: "FK_competicion_organizacion_organizacion_id",
                        column: x => x.organizacion_id,
                        principalTable: "organizacion",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_competicion_usuario_organizador_id",
                        column: x => x.organizador_id,
                        principalTable: "usuario",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "jugador",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    organizacion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    nombre = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: false),
                    apellidos = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: true),
                    fecha_nacimiento = table.Column<DateOnly>(type: "date", nullable: true),
                    genero = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: true),
                    nivel = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: true),
                    mano_dominante = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_jugador", x => x.id);
                    table.ForeignKey(
                        name: "FK_jugador_organizacion_organizacion_id",
                        column: x => x.organizacion_id,
                        principalTable: "organizacion",
                        principalColumn: "id");
                    table.ForeignKey(
                        name: "FK_jugador_usuario_usuario_id",
                        column: x => x.usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "entrenador_equipo",
                columns: table => new
                {
                    equipo_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_entrenador_equipo", x => new { x.equipo_id, x.usuario_id });
                    table.ForeignKey(
                        name: "FK_entrenador_equipo_equipo_equipo_id",
                        column: x => x.equipo_id,
                        principalTable: "equipo",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_entrenador_equipo_usuario_usuario_id",
                        column: x => x.usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "pista",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    sede_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: false),
                    superficie = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: true),
                    deporte = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_pista", x => x.id);
                    table.ForeignKey(
                        name: "FK_pista_sede_sede_id",
                        column: x => x.sede_id,
                        principalTable: "sede",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "asignacion_rol",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    rol_id = table.Column<short>(type: "smallint", nullable: false),
                    organizacion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    competicion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_asignacion_rol", x => x.id);
                    table.ForeignKey(
                        name: "FK_asignacion_rol_competicion_competicion_id",
                        column: x => x.competicion_id,
                        principalTable: "competicion",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_asignacion_rol_organizacion_organizacion_id",
                        column: x => x.organizacion_id,
                        principalTable: "organizacion",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_asignacion_rol_rol_rol_id",
                        column: x => x.rol_id,
                        principalTable: "rol",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_asignacion_rol_usuario_usuario_id",
                        column: x => x.usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "categoria",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    competicion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    nombre = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: false),
                    genero = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: true),
                    edad_min = table.Column<short>(type: "smallint", nullable: true),
                    edad_max = table.Column<short>(type: "smallint", nullable: true),
                    nivel = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_categoria", x => x.id);
                    table.CheckConstraint("ck_categoria_edades", "[edad_max] IS NULL OR [edad_min] IS NULL OR [edad_max] >= [edad_min]");
                    table.ForeignKey(
                        name: "FK_categoria_competicion_competicion_id",
                        column: x => x.competicion_id,
                        principalTable: "competicion",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "competicion_org",
                columns: table => new
                {
                    competicion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    organizacion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    estado_invitacion = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false, defaultValue: "PENDIENTE")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_competicion_org", x => new { x.competicion_id, x.organizacion_id });
                    table.ForeignKey(
                        name: "FK_competicion_org_competicion_competicion_id",
                        column: x => x.competicion_id,
                        principalTable: "competicion",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_competicion_org_organizacion_organizacion_id",
                        column: x => x.organizacion_id,
                        principalTable: "organizacion",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "equipo_miembro",
                columns: table => new
                {
                    equipo_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    jugador_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    capitan = table.Column<bool>(type: "bit", nullable: false),
                    fecha_alta = table.Column<DateOnly>(type: "date", nullable: false, defaultValueSql: "CAST(SYSDATETIME() AS date)")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_equipo_miembro", x => new { x.equipo_id, x.jugador_id });
                    table.ForeignKey(
                        name: "FK_equipo_miembro_equipo_equipo_id",
                        column: x => x.equipo_id,
                        principalTable: "equipo",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_equipo_miembro_jugador_jugador_id",
                        column: x => x.jugador_id,
                        principalTable: "jugador",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "invitacion",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    organizacion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    email = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: false),
                    rol_id = table.Column<short>(type: "smallint", nullable: false),
                    jugador_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()"),
                    aplicada_en = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                    caduca_en = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "DATEADD(day, 30, SYSDATETIMEOFFSET())")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_invitacion", x => x.id);
                    table.ForeignKey(
                        name: "FK_invitacion_jugador_jugador_id",
                        column: x => x.jugador_id,
                        principalTable: "jugador",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_invitacion_organizacion_organizacion_id",
                        column: x => x.organizacion_id,
                        principalTable: "organizacion",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_invitacion_rol_rol_id",
                        column: x => x.rol_id,
                        principalTable: "rol",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "tutor_jugador",
                columns: table => new
                {
                    tutor_usuario_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    jugador_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    parentesco = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_tutor_jugador", x => new { x.tutor_usuario_id, x.jugador_id });
                    table.ForeignKey(
                        name: "FK_tutor_jugador_jugador_jugador_id",
                        column: x => x.jugador_id,
                        principalTable: "jugador",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_tutor_jugador_usuario_tutor_usuario_id",
                        column: x => x.tutor_usuario_id,
                        principalTable: "usuario",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "inscripcion",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    categoria_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    equipo_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    estado = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false, defaultValue: "PENDIENTE"),
                    fecha = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_inscripcion", x => x.id);
                    table.ForeignKey(
                        name: "FK_inscripcion_categoria_categoria_id",
                        column: x => x.categoria_id,
                        principalTable: "categoria",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_inscripcion_equipo_equipo_id",
                        column: x => x.equipo_id,
                        principalTable: "equipo",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "jornada",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    categoria_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    numero = table.Column<short>(type: "smallint", nullable: false),
                    fecha = table.Column<DateOnly>(type: "date", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_jornada", x => x.id);
                    table.ForeignKey(
                        name: "FK_jornada_categoria_categoria_id",
                        column: x => x.categoria_id,
                        principalTable: "categoria",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "encuentro",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    jornada_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    local_inscripcion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    visitante_inscripcion_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    pista_id = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                    fecha_hora = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                    estado = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false, defaultValue: "PROGRAMADO"),
                    puntos_local = table.Column<short>(type: "smallint", nullable: false),
                    puntos_visitante = table.Column<short>(type: "smallint", nullable: false),
                    updated_at = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false, defaultValueSql: "SYSDATETIMEOFFSET()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_encuentro", x => x.id);
                    table.CheckConstraint("ck_encuentro_distintos", "[local_inscripcion_id] <> [visitante_inscripcion_id]");
                    table.ForeignKey(
                        name: "FK_encuentro_inscripcion_local_inscripcion_id",
                        column: x => x.local_inscripcion_id,
                        principalTable: "inscripcion",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_encuentro_inscripcion_visitante_inscripcion_id",
                        column: x => x.visitante_inscripcion_id,
                        principalTable: "inscripcion",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_encuentro_jornada_jornada_id",
                        column: x => x.jornada_id,
                        principalTable: "jornada",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_encuentro_pista_pista_id",
                        column: x => x.pista_id,
                        principalTable: "pista",
                        principalColumn: "id");
                });

            migrationBuilder.CreateTable(
                name: "partido",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    encuentro_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    orden = table.Column<short>(type: "smallint", nullable: false),
                    tipo = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    lado_ganador = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_partido", x => x.id);
                    table.ForeignKey(
                        name: "FK_partido_encuentro_encuentro_id",
                        column: x => x.encuentro_id,
                        principalTable: "encuentro",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "partido_jugador",
                columns: table => new
                {
                    partido_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    jugador_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    lado = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_partido_jugador", x => new { x.partido_id, x.jugador_id });
                    table.ForeignKey(
                        name: "FK_partido_jugador_jugador_jugador_id",
                        column: x => x.jugador_id,
                        principalTable: "jugador",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_partido_jugador_partido_partido_id",
                        column: x => x.partido_id,
                        principalTable: "partido",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "set_partido",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uniqueidentifier", nullable: false, defaultValueSql: "NEWSEQUENTIALID()"),
                    partido_id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    numero = table.Column<short>(type: "smallint", nullable: false),
                    juegos_local = table.Column<short>(type: "smallint", nullable: false),
                    juegos_visitante = table.Column<short>(type: "smallint", nullable: false),
                    tiebreak_local = table.Column<short>(type: "smallint", nullable: true),
                    tiebreak_visitante = table.Column<short>(type: "smallint", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_set_partido", x => x.id);
                    table.ForeignKey(
                        name: "FK_set_partido_partido_partido_id",
                        column: x => x.partido_id,
                        principalTable: "partido",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.InsertData(
                table: "rol",
                columns: new[] { "id", "codigo", "nombre" },
                values: new object[,]
                {
                    { (short)1, "ADMINISTRADOR", "Administrador" },
                    { (short)2, "ADMIN_ESCUELAS", "Administrador de escuelas" },
                    { (short)3, "ENTRENADOR", "Entrenador" },
                    { (short)4, "TUTOR", "Padre/Madre o tutor" },
                    { (short)5, "JUGADOR", "Jugador" },
                    { (short)6, "ORGANIZADOR_LIGAS", "Organizador de ligas" }
                });

            migrationBuilder.CreateIndex(
                name: "IX_asignacion_rol_competicion_id",
                table: "asignacion_rol",
                column: "competicion_id");

            migrationBuilder.CreateIndex(
                name: "IX_asignacion_rol_organizacion_id",
                table: "asignacion_rol",
                column: "organizacion_id");

            migrationBuilder.CreateIndex(
                name: "IX_asignacion_rol_rol_id",
                table: "asignacion_rol",
                column: "rol_id");

            migrationBuilder.CreateIndex(
                name: "uq_asignacion_rol",
                table: "asignacion_rol",
                columns: new[] { "usuario_id", "rol_id", "organizacion_id", "competicion_id" },
                unique: true,
                filter: "[organizacion_id] IS NOT NULL AND [competicion_id] IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_categoria_competicion_id_nombre",
                table: "categoria",
                columns: new[] { "competicion_id", "nombre" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_competicion_organizacion_id",
                table: "competicion",
                column: "organizacion_id");

            migrationBuilder.CreateIndex(
                name: "IX_competicion_organizador_id",
                table: "competicion",
                column: "organizador_id");

            migrationBuilder.CreateIndex(
                name: "IX_competicion_org_organizacion_id",
                table: "competicion_org",
                column: "organizacion_id");

            migrationBuilder.CreateIndex(
                name: "IX_encuentro_jornada_id",
                table: "encuentro",
                column: "jornada_id");

            migrationBuilder.CreateIndex(
                name: "IX_encuentro_local_inscripcion_id",
                table: "encuentro",
                column: "local_inscripcion_id");

            migrationBuilder.CreateIndex(
                name: "IX_encuentro_pista_id",
                table: "encuentro",
                column: "pista_id");

            migrationBuilder.CreateIndex(
                name: "IX_encuentro_visitante_inscripcion_id",
                table: "encuentro",
                column: "visitante_inscripcion_id");

            migrationBuilder.CreateIndex(
                name: "IX_entrenador_equipo_usuario_id",
                table: "entrenador_equipo",
                column: "usuario_id");

            migrationBuilder.CreateIndex(
                name: "IX_equipo_organizacion_id_nombre",
                table: "equipo",
                columns: new[] { "organizacion_id", "nombre" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_equipo_miembro_jugador_id",
                table: "equipo_miembro",
                column: "jugador_id");

            migrationBuilder.CreateIndex(
                name: "IX_inscripcion_categoria_id_equipo_id",
                table: "inscripcion",
                columns: new[] { "categoria_id", "equipo_id" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_inscripcion_equipo_id",
                table: "inscripcion",
                column: "equipo_id");

            migrationBuilder.CreateIndex(
                name: "idx_invitacion_email",
                table: "invitacion",
                column: "email",
                filter: "[aplicada_en] IS NULL");

            migrationBuilder.CreateIndex(
                name: "IX_invitacion_jugador_id",
                table: "invitacion",
                column: "jugador_id");

            migrationBuilder.CreateIndex(
                name: "IX_invitacion_organizacion_id",
                table: "invitacion",
                column: "organizacion_id");

            migrationBuilder.CreateIndex(
                name: "IX_invitacion_rol_id",
                table: "invitacion",
                column: "rol_id");

            migrationBuilder.CreateIndex(
                name: "IX_jornada_categoria_id_numero",
                table: "jornada",
                columns: new[] { "categoria_id", "numero" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_jugador_organizacion_id",
                table: "jugador",
                column: "organizacion_id");

            migrationBuilder.CreateIndex(
                name: "IX_jugador_usuario_id",
                table: "jugador",
                column: "usuario_id",
                unique: true,
                filter: "[usuario_id] IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_partido_encuentro_id_orden",
                table: "partido",
                columns: new[] { "encuentro_id", "orden" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_partido_jugador_jugador_id",
                table: "partido_jugador",
                column: "jugador_id");

            migrationBuilder.CreateIndex(
                name: "IX_permiso_codigo",
                table: "permiso",
                column: "codigo",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_pista_sede_id",
                table: "pista",
                column: "sede_id");

            migrationBuilder.CreateIndex(
                name: "IX_rol_codigo",
                table: "rol",
                column: "codigo",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_rol_permiso_permiso_id",
                table: "rol_permiso",
                column: "permiso_id");

            migrationBuilder.CreateIndex(
                name: "IX_sede_organizacion_id",
                table: "sede",
                column: "organizacion_id");

            migrationBuilder.CreateIndex(
                name: "IX_set_partido_partido_id_numero",
                table: "set_partido",
                columns: new[] { "partido_id", "numero" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_tutor_jugador_jugador_id",
                table: "tutor_jugador",
                column: "jugador_id");

            migrationBuilder.CreateIndex(
                name: "IX_usuario_email",
                table: "usuario",
                column: "email",
                unique: true);

            ClasificacionView.Create(migrationBuilder);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            ClasificacionView.Drop(migrationBuilder);

            migrationBuilder.DropTable(
                name: "asignacion_rol");

            migrationBuilder.DropTable(
                name: "competicion_org");

            migrationBuilder.DropTable(
                name: "entrenador_equipo");

            migrationBuilder.DropTable(
                name: "equipo_miembro");

            migrationBuilder.DropTable(
                name: "invitacion");

            migrationBuilder.DropTable(
                name: "partido_jugador");

            migrationBuilder.DropTable(
                name: "rol_permiso");

            migrationBuilder.DropTable(
                name: "set_partido");

            migrationBuilder.DropTable(
                name: "tutor_jugador");

            migrationBuilder.DropTable(
                name: "permiso");

            migrationBuilder.DropTable(
                name: "rol");

            migrationBuilder.DropTable(
                name: "partido");

            migrationBuilder.DropTable(
                name: "jugador");

            migrationBuilder.DropTable(
                name: "encuentro");

            migrationBuilder.DropTable(
                name: "inscripcion");

            migrationBuilder.DropTable(
                name: "jornada");

            migrationBuilder.DropTable(
                name: "pista");

            migrationBuilder.DropTable(
                name: "equipo");

            migrationBuilder.DropTable(
                name: "categoria");

            migrationBuilder.DropTable(
                name: "sede");

            migrationBuilder.DropTable(
                name: "competicion");

            migrationBuilder.DropTable(
                name: "organizacion");

            migrationBuilder.DropTable(
                name: "usuario");
        }
    }
}
