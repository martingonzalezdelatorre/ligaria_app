// ROL: jugador registrado (cuenta JUGADOR) — sin grupo, con amigos, perfil, mensajes, ranking.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { montar, U, GANA_LOCAL } from './fixture.js';

let f;
before(async () => { f = await montar(); });

const crearAmistoso = (uid, local, visit, grupo = null) => f.rpc(uid,
  'select public.crear_amistoso(p_deporte => \'PADEL\', p_local => $1::uuid[], p_visitante => $2::uuid[], p_grupo => $3::uuid) as id',
  [`{${local.join(',')}}`, `{${visit.join(',')}}`, grupo]);
const noBuscable = (u) => f.rpc(u, 'update perfil set buscable=false where id=$1', [u]);
const buscable = (u) => f.rpc(u, 'update perfil set buscable=true where id=$1', [u]);

test('al registrarse se crea su perfil con tipo JUGADOR y sin comercio', async () => {
  const p = await f.rows(U.ajeno, 'select tipo_cuenta, email from perfil where id = $1', [U.ajeno]);
  assert.equal(p[0].tipo_cuenta, 'JUGADOR');
  const n = (await f.db.query('select count(*)::int n from comercio where owner_id = $1', [U.ajeno])).rows[0].n;
  assert.equal(n, 0);
});

test('sin grupo: no ve grupos, ligas ni perfiles ajenos', async () => {
  assert.equal((await f.rows(U.ajeno, 'select * from grupo')).length, 0);
  assert.equal((await f.rows(U.ajeno, 'select * from liga')).length, 0);
  assert.equal((await f.rows(U.ajeno, 'select * from grupo_miembro')).length, 0);
  const perfiles = await f.rows(U.ajeno, 'select id from perfil');
  assert.deepEqual(perfiles.map((x) => x.id), [U.ajeno]);
});

test('crear un grupo: queda como ADMIN y como creador', async () => {
  const gid = (await f.rpc(U.ajeno, "select public.crear_grupo('  Mi grupo  ', ' desc ') as id")).rows[0].id;
  const g = (await f.rows(U.ajeno, 'select nombre, descripcion, creado_por from grupo where id = $1', [gid]))[0];
  assert.equal(g.nombre, 'Mi grupo');
  assert.equal(g.descripcion, 'desc');
  assert.equal(g.creado_por, U.ajeno);
  const m = (await f.rows(U.ajeno, 'select rol from grupo_miembro where grupo_id = $1', [gid]))[0];
  assert.equal(m.rol, 'ADMIN');
});

test('nombre de grupo demasiado corto o vacío se rechaza', async () => {
  await f.falla(U.ajeno, "select public.crear_grupo('a')", /check|violates/i);
  await f.falla(U.ajeno, "select public.crear_grupo('   ')", /check|violates/i);
});

test('no puede insertar directamente en grupo ni grupo_miembro (solo por RPC)', async () => {
  await f.falla(U.ajeno, "insert into grupo(nombre) values ('Directo')", /permission denied|row-level/i);
  await f.falla(U.ajeno, `insert into grupo_miembro(grupo_id, usuario_id, rol) values ('${f.g}', '${U.ajeno}', 'ADMIN')`, /permission denied|row-level/i);
});

test('código de invitación inválido se rechaza; válido (minúsculas y con espacios) une al grupo', async () => {
  await f.falla(U.ajeno, "select public.unirse_a_grupo('ZZZZZZZZZZ')", /no v[aá]lido/i);
  const gid = (await f.rpc(U.creador, "select public.crear_grupo('Cod') as id")).rows[0].id;
  const cod = (await f.rows(U.creador, 'select codigo_invitacion c from grupo where id = $1', [gid]))[0].c;
  await f.rpc(U.ajeno, 'select public.unirse_a_grupo($1)', [`  ${cod.toLowerCase()} `]);
  assert.equal((await f.rows(U.ajeno, 'select 1 from grupo_miembro where grupo_id = $1 and usuario_id = $2', [gid, U.ajeno])).length, 1);
});

test('unirse dos veces al mismo grupo es idempotente', async () => {
  await f.rpc(U.miembro1, 'select public.unirse_a_grupo($1)', [f.codigo]);
  assert.equal((await f.rows(U.miembro1, 'select 1 from grupo_miembro where grupo_id = $1 and usuario_id = $2', [f.g, U.miembro1])).length, 1);
});

test('el jugador edita los campos permitidos de su perfil', async () => {
  await f.rpc(U.ajeno, "update perfil set nombre='Pepe', apodo='pep', provincia='Madrid', localidad='Getafe', telefono='600123456', telefono_visible=true, buscable=true, ranking_global=true where id = $1", [U.ajeno]);
  const p = (await f.rows(U.ajeno, 'select nombre, apodo, provincia from perfil where id = $1', [U.ajeno]))[0];
  assert.deepEqual({ ...p }, { nombre: 'Pepe', apodo: 'pep', provincia: 'Madrid' });
});

test('el jugador NO puede cambiar email ni tipo_cuenta (escalada a TIENDA)', async () => {
  await f.falla(U.ajeno, "update perfil set email='otro@x.es' where id = $1", /permission denied/i, [U.ajeno]);
  await f.falla(U.ajeno, "update perfil set tipo_cuenta='TIENDA' where id = $1", /permission denied/i, [U.ajeno]);
});

test('no puede editar el perfil de otra persona', async () => {
  const r = await f.rpc(U.ajeno, "update perfil set nombre='Hackeado' where id = $1", [U.miembro1]);
  assert.equal(r.affectedRows, 0);
});

test('teléfono: longitud fuera de rango se rechaza', async () => {
  await f.falla(U.ajeno, "update perfil set telefono='123' where id = $1", /check|violates/i, [U.ajeno]);
});

// ----- Amistosos sin grupo y amigos -----
test('amistoso con un desconocido (sin amistad ni grupo común) se rechaza', async () => {
  await f.falla(U.ajeno, `select public.crear_amistoso('PADEL', '{${U.ajeno}}', '{${U.tienda2}}')`, /amigos|miembros/i);
});

test('amistoso con jugador en los dos lados, tamaños distintos o repetido se rechaza', async () => {
  await f.falla(U.miembro1, `select public.crear_amistoso('PADEL', '{${U.miembro1}}', '{${U.miembro1}}')`, /dos lados/i);
  await f.falla(U.miembro1, `select public.crear_amistoso('PADEL', '{${U.miembro1}}', '{${U.miembro2},${U.creador}}')`, /mismo n/i);
  await f.falla(U.miembro1, `select public.crear_amistoso('PADEL', '{${U.miembro1},${U.miembro1}}', '{${U.miembro2},${U.creador}}')`, /repetido/i);
});

test('compañeros de grupo pueden jugar un amistoso sin grupo; terceros no lo ven', async () => {
  const a = (await crearAmistoso(U.miembro1, [U.miembro1], [U.miembro2])).rows[0].id;
  assert.equal((await f.rows(U.miembro2, 'select 1 from amistoso where id = $1', [a])).length, 1);
  assert.equal((await f.rows(U.ajeno, 'select 1 from amistoso where id = $1', [a])).length, 0);
  assert.equal((await f.rows(U.creador, 'select 1 from amistoso where id = $1', [a])).length, 0,
    'un miembro del grupo que no juega no ve un amistoso sin grupo');
});

test('invitar a un grupo crea un contacto: el invitador sigue pudiendo jugar con el invitado tras salir', async () => {
  const gid = (await f.rpc(U.creador, "select public.crear_grupo('Invitaciones') as id")).rows[0].id;
  const cod = (await f.rows(U.creador, 'select codigo_invitacion c from grupo where id = $1', [gid]))[0].c;
  await f.rpc(U.ajeno, 'select public.unirse_a_grupo($1)', [cod]);
  const c = await f.rows(U.creador, 'select contacto_id from contacto');
  assert.ok(c.some((x) => x.contacto_id === U.ajeno));
  await f.rpc(U.ajeno, 'select public.salir_de_grupo($1)', [gid]);
  const a = (await crearAmistoso(U.creador, [U.creador], [U.ajeno])).rows[0].id;
  assert.ok(a);
  assert.equal((await f.rows(U.ajeno, 'select 1 from amistoso where id = $1', [a])).length, 1);
});

test('la relación de contacto es unidireccional para crear amistosos', async () => {
  const gid = (await f.rpc(U.otroAdmin, "select public.crear_grupo('Unidireccional') as id")).rows[0].id;
  const cod = (await f.rows(U.otroAdmin, 'select codigo_invitacion c from grupo where id = $1', [gid]))[0].c;
  await f.rpc(U.miembro2, 'select public.unirse_a_grupo($1)', [cod]);
  await f.rpc(U.miembro2, 'select public.salir_de_grupo($1)', [gid]);
  // otroAdmin invitó a miembro2 → puede jugar con él; al revés, no.
  assert.ok((await crearAmistoso(U.otroAdmin, [U.otroAdmin], [U.miembro2])).rows[0].id);
  await f.falla(U.miembro2, `select public.crear_amistoso('PADEL', '{${U.miembro2}}', '{${U.otroAdmin}}')`, /amigos|miembros/i);
});

test('resultado de amistoso sin grupo: lo registra un jugador, no un ajeno', async () => {
  const a = (await crearAmistoso(U.miembro1, [U.miembro1], [U.miembro2])).rows[0].id;
  await f.falla(U.ajeno, 'select public.registrar_resultado_amistoso($1, $2::jsonb)', /no puedes|no encontrado/i, [a, GANA_LOCAL]);
  const r = await f.rpc(U.miembro1, 'select public.registrar_resultado_amistoso($1, $2::jsonb) g', [a, GANA_LOCAL]);
  assert.equal(r.rows[0].g, 'LOCAL');
});

test('validación de sets: faltan sets, set empatado, set tras decidirse, formato, negativos', async () => {
  const a = (await crearAmistoso(U.miembro1, [U.miembro1], [U.miembro2])).rows[0].id;
  const intento = (js) => f.falla(U.miembro1, 'select public.registrar_resultado_amistoso($1, $2::jsonb)', /sets|set |decidido|llega|formato/i, [a, js]);
  await intento('[]');
  await intento('[{"local":6,"visitante":3}]');
  await intento('[{"local":6,"visitante":6},{"local":6,"visitante":4}]');
  await intento('[{"local":6,"visitante":3},{"local":6,"visitante":4},{"local":6,"visitante":0}]');
  await intento('{"local":6}');
  await intento('[{"local":6,"visitante":3},{"local":-1,"visitante":4}]');
});

// ----- Social: búsqueda, amigos, whatsapp, mensajes -----
test('buscar_jugadores: solo ve a los buscables y nunca a sí mismo', async () => {
  await noBuscable(U.miembro2);
  const r = await f.rows(U.ajeno, 'select id from public.buscar_jugadores()');
  assert.ok(!r.some((x) => x.id === U.ajeno));
  assert.ok(!r.some((x) => x.id === U.miembro2), 'no buscable no aparece');
  assert.ok(r.some((x) => x.id === U.creador));
  await buscable(U.miembro2);
});

test('buscar_jugadores: filtro por texto y provincia', async () => {
  await f.rpc(U.creador, "update perfil set provincia='Sevilla', apodo='Capitán' where id=$1", [U.creador]);
  assert.deepEqual((await f.rows(U.ajeno, "select id from public.buscar_jugadores(p_texto => 'capit')")).map((x) => x.id), [U.creador]);
  assert.deepEqual((await f.rows(U.ajeno, "select id from public.buscar_jugadores(p_provincia => 'sevilla')")).map((x) => x.id), [U.creador]);
  assert.equal((await f.rows(U.ajeno, "select id from public.buscar_jugadores(p_texto => 'zzzz')")).length, 0);
});

test('añadir amigo: a un buscable sí; a uno no buscable sin relación o a uno mismo, no', async () => {
  await f.rpc(U.ajeno, 'select public.anadir_amigo($1)', [U.creador]);
  await noBuscable(U.miembro2);
  await f.falla(U.tienda1, 'select public.anadir_amigo($1)', /no puedes/i, [U.miembro2]);
  await f.falla(U.ajeno, 'select public.anadir_amigo($1)', /no puedes/i, [U.ajeno]);
  await buscable(U.miembro2);
});

test('WhatsApp: solo si el dueño lo comparte', async () => {
  await f.rpc(U.creador, "update perfil set telefono='611222333', telefono_visible=false where id=$1", [U.creador]);
  assert.equal((await f.rows(U.ajeno, 'select public.whatsapp_de($1) t', [U.creador]))[0].t, null);
  await f.rpc(U.creador, 'update perfil set telefono_visible=true where id=$1', [U.creador]);
  assert.equal((await f.rows(U.ajeno, 'select public.whatsapp_de($1) t', [U.creador]))[0].t, '611222333');
});

test('mensajes: enviar, leer solo los propios, marcar leídos, conversaciones', async () => {
  await f.rpc(U.ajeno, "select public.enviar_mensaje($1, '  hola  ')", [U.creador]);
  assert.equal((await f.rows(U.creador, 'select texto from mensaje'))[0].texto, 'hola');
  assert.equal((await f.rows(U.miembro1, 'select * from mensaje')).length, 0, 'un tercero no ve mensajes ajenos');
  const bandeja = await f.rows(U.creador, 'select con_id, sin_leer from public.mis_conversaciones()');
  assert.equal(bandeja[0].con_id, U.ajeno);
  assert.equal(Number(bandeja[0].sin_leer), 1);
  await f.rpc(U.creador, 'select public.marcar_leidos($1)', [U.ajeno]);
  assert.equal(Number((await f.rows(U.creador, 'select sin_leer from public.mis_conversaciones()'))[0].sin_leer), 0);
});

test('mensajes: no se inserta directamente; no a uno mismo; ni vacío ni >1000 caracteres', async () => {
  await f.falla(U.ajeno, `insert into mensaje(de, para, texto) values ('${U.ajeno}', '${U.creador}', 'x')`, /permission denied/i);
  await f.falla(U.ajeno, 'select public.enviar_mensaje($1, $2)', /no puedes/i, [U.ajeno, 'yo']);
  await f.falla(U.ajeno, 'select public.enviar_mensaje($1, $2)', /check|violates/i, [U.creador, '   ']);
  await f.falla(U.ajeno, 'select public.enviar_mensaje($1, $2)', /check|violates/i, [U.creador, 'x'.repeat(1001)]);
});

test('mensajes: no se puede escribir a quien no es buscable y no tiene relación', async () => {
  await noBuscable(U.miembro2);
  await f.falla(U.tienda1, 'select public.enviar_mensaje($1, $2)', /no puedes/i, [U.miembro2, 'hola']);
  await buscable(U.miembro2);
});

test('con notificaciones desactivadas el mensaje se entrega igualmente (sin aviso)', async () => {
  await f.rpc(U.miembro1, 'update perfil set notificaciones=false where id=$1', [U.miembro1]);
  await f.rpc(U.ajeno, "select public.enviar_mensaje($1, 'sin aviso')", [U.miembro1]);
  assert.equal((await f.rows(U.miembro1, "select 1 from mensaje where texto='sin aviso'")).length, 1);
  assert.equal((await f.rows(U.miembro1, 'select 1 from notificacion')).length, 0);
  await f.rpc(U.miembro1, 'update perfil set notificaciones=true where id=$1', [U.miembro1]);
});

test('notificaciones: solo ve y marca como leídas las propias', async () => {
  await f.rpc(U.ajeno, "select public.enviar_mensaje($1, 'ping')", [U.creador]);
  assert.ok((await f.rows(U.creador, 'select id from notificacion')).length >= 1);
  assert.equal((await f.rows(U.miembro1, "select 1 from notificacion where usuario_id = $1", [U.creador])).length, 0);
  await f.rpc(U.creador, 'update notificacion set leida_at = now()');
  await f.falla(U.creador, "update notificacion set titulo='x'", /permission denied/i);
});

test('preferencias de notificación: solo las propias y se respetan', async () => {
  await f.rpc(U.ajeno, "insert into notificacion_preferencia(usuario_id, tipo, app, email) values ($1, 'mensaje', false, false)", [U.ajeno]);
  await f.falla(U.ajeno, "insert into notificacion_preferencia(usuario_id, tipo) values ($1, 'mensaje')", /row-level|violates/i, [U.creador]);
  await f.rpc(U.creador, "select public.enviar_mensaje($1,'a')", [U.ajeno]);
  assert.equal((await f.rows(U.ajeno, "select 1 from notificacion where tipo='mensaje'")).length, 0);
});

// ----- Ranking opt-in -----
test('ranking global: solo quienes se unieron y con resultado confirmado por todos', async () => {
  const a = (await crearAmistoso(U.miembro1, [U.miembro1], [U.miembro2])).rows[0].id;
  await f.rpc(U.miembro1, 'select public.registrar_resultado_amistoso($1, $2::jsonb)', [a, GANA_LOCAL]);
  await f.rpc(U.miembro1, 'update perfil set ranking_global=true where id=$1', [U.miembro1]);
  await f.rpc(U.miembro2, 'update perfil set ranking_global=true where id=$1', [U.miembro2]);
  let r = await f.rows(U.ajeno, 'select usuario_id, jugados from public.ranking_global()');
  assert.ok(!r.some((x) => x.usuario_id === U.miembro1 && Number(x.jugados) > 0), 'sin confirmar el rival no puntúa');
  await f.rpc(U.miembro2, 'select public.confirmar_resultado($1, null)', [a]);
  r = await f.rows(U.ajeno, 'select usuario_id, ganados, puntos from public.ranking_global()');
  const m1 = r.find((x) => x.usuario_id === U.miembro1);
  assert.equal(Number(m1.ganados), 1);
  assert.equal(Number(m1.puntos), 10);
  assert.ok(!r.some((x) => x.usuario_id === U.creador), 'quien no se unió no aparece');
});

test('estadisticas_mias funciona sin partidos', async () => {
  const r = await f.rows(U.tienda1, 'select * from public.estadisticas_mias()');
  assert.ok(Array.isArray(r));
});
