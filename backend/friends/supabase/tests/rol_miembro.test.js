// ROL: miembro de grupo (rol MIEMBRO) — ve y juega, pero no administra.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { montar, U, GANA_LOCAL } from './fixture.js';

let f, liga, p1, p2, p3, partidoPropio, partidoAjeno;
const M1 = () => U.miembro1;

const amistoso = (uid, local, visit, grupo) => f.rpc(uid,
  'select public.crear_amistoso(p_deporte => \'PADEL\', p_local => $1::uuid[], p_visitante => $2::uuid[], p_grupo => $3::uuid) as id',
  [`{${local.join(',')}}`, `{${visit.join(',')}}`, grupo]).then((r) => r.rows[0].id);

before(async () => {
  f = await montar();
  // El administrador prepara una liga con 3 jugadores y su calendario.
  liga = (await f.rpc(U.admin2, "insert into liga(grupo_id, nombre, deporte, creado_por) values ($1, 'Liga de prueba', 'PADEL', $2) returning id", [f.g, U.admin2])).rows[0].id;
  const parts = [];
  for (const [n, u] of [['M1', U.miembro1], ['M2', U.miembro2], ['CR', U.creador]]) {
    const p = (await f.rpc(U.admin2, 'insert into participante(liga_id, nombre) values ($1, $2) returning id', [liga, n])).rows[0].id;
    await f.rpc(U.admin2, 'insert into participante_jugador(participante_id, liga_id, usuario_id) values ($1, $2, $3)', [p, liga, u]);
    parts.push(p);
  }
  [p1, p2, p3] = parts;
  await f.rpc(U.admin2, 'select public.generar_calendario($1)', [liga]);
  const ps = (await f.rows(U.admin2, 'select id, local_id, visitante_id from partido where liga_id = $1', [liga]));
  const conM1 = ps.filter((x) => [x.local_id, x.visitante_id].includes(p1));
  partidoPropio = conM1[0].id;
  partidoAjeno = ps.find((x) => ![x.local_id, x.visitante_id].includes(p1)).id;
});

test('ve su grupo, el resto de miembros y sus perfiles; no ve grupos ajenos', async () => {
  const g = await f.rows(M1(), 'select id, rol from v_mis_grupos');
  assert.equal(g.length, 1);
  assert.equal(g[0].rol, 'MIEMBRO');
  assert.equal((await f.rows(M1(), 'select 1 from grupo_miembro where grupo_id = $1', [f.g])).length, 4);
  const perfiles = (await f.rows(M1(), 'select id from perfil')).map((x) => x.id);
  assert.ok(perfiles.includes(U.creador) && perfiles.includes(U.miembro2));
  assert.ok(!perfiles.includes(U.otroAdmin) && !perfiles.includes(U.ajeno));
  assert.equal((await f.rows(M1(), 'select 1 from grupo where id = $1', [f.g2])).length, 0);
});

test('ve las ligas, participantes, partidos y clasificación de su grupo', async () => {
  assert.equal((await f.rows(M1(), 'select 1 from liga')).length, 1);
  assert.equal((await f.rows(M1(), 'select 1 from participante')).length, 3);
  assert.equal((await f.rows(M1(), 'select 1 from partido')).length, 3);
  assert.equal((await f.rows(M1(), 'select 1 from clasificacion')).length, 3);
});

test('NO puede modificar ni borrar el grupo', async () => {
  assert.equal((await f.rpc(M1(), "update grupo set nombre = 'Mío' where id = $1", [f.g])).affectedRows, 0);
  assert.equal((await f.rpc(M1(), 'delete from grupo where id = $1', [f.g])).affectedRows, 0);
  assert.equal((await f.rows(U.creador, 'select nombre from grupo where id = $1', [f.g]))[0].nombre, 'Pádel');
});

test('NO puede regenerar el código de invitación', async () => {
  await f.falla(M1(), 'select public.regenerar_codigo($1)', /administrador/i, [f.g]);
});

test('NO puede cambiar roles, promoverse, ni expulsar a otros', async () => {
  const sube = await f.rpc(M1(), "update grupo_miembro set rol='ADMIN' where grupo_id=$1 and usuario_id=$2", [f.g, M1()]);
  assert.equal(sube.affectedRows, 0);
  assert.equal((await f.rpc(M1(), 'delete from grupo_miembro where grupo_id=$1 and usuario_id=$2', [f.g, U.miembro2])).affectedRows, 0);
  assert.equal((await f.rows(M1(), "select rol from grupo_miembro where usuario_id=$1 and grupo_id=$2", [M1(), f.g]))[0].rol, 'MIEMBRO');
});

test('NO puede crear ligas (solo el admin) ni siquiera en su grupo', async () => {
  await f.falla(M1(), "insert into liga(grupo_id, nombre, deporte, creado_por) values ($1, 'Liga pirata', 'PADEL', $2)", /row-level/i, [f.g, M1()]);
});

test('NO puede tocar participantes, jugadores de liga ni generar calendario', async () => {
  await f.falla(M1(), "insert into participante(liga_id, nombre) values ($1, 'Intruso')", /row-level/i, [liga]);
  assert.equal((await f.rpc(M1(), "delete from participante where liga_id = $1", [liga])).affectedRows, 0);
  await f.falla(M1(), 'select public.generar_calendario($1)', /administrador|en marcha/i, [liga]);
});

test('NO puede añadir contactos al grupo (solo admin)', async () => {
  await f.falla(M1(), 'select public.anadir_contacto_a_grupo($1, $2)', /administrador/i, [f.g, U.ajeno]);
});

test('NO puede escribir sets ni puntos directamente', async () => {
  await f.falla(M1(), `insert into set_partido(partido_id, numero, juegos_local, juegos_visitante) values ('${partidoPropio}', 1, 6, 0)`, /permission denied/i);
  await f.falla(M1(), `insert into resultado_confirmacion(amistoso_id, usuario_id) values (null, '${M1()}')`, /permission denied/i);
});

test('partido de liga: el jugador cambia fecha y lugar, pero no ganador ni participantes', async () => {
  const r = await f.rpc(M1(), "update partido set fecha_hora = now() + interval '3 day', lugar='Pista 2' where id = $1", [partidoPropio]);
  assert.equal(r.affectedRows, 1);
  await f.falla(M1(), "update partido set ganador='LOCAL' where id = $1", /administrador/i, [partidoPropio]);
  await f.falla(M1(), "update partido set estado='JUGADO' where id = $1", /registrar_resultado|administrador/i, [partidoPropio]);
});

test('partido de liga ajeno: no puede cambiarlo ni registrar su resultado', async () => {
  assert.equal((await f.rpc(M1(), "update partido set lugar='x' where id = $1", [partidoAjeno])).affectedRows, 0);
  await f.falla(M1(), 'select public.registrar_resultado($1, $2::jsonb)', /no puedes/i, [partidoAjeno, GANA_LOCAL]);
});

test('partido de liga propio: registrar resultado inválido falla y válido funciona', async () => {
  await f.falla(M1(), 'select public.registrar_resultado($1, $2::jsonb)', /sets|set /i, [partidoPropio, '[{"local":6,"visitante":3}]']);
  const r = await f.rpc(M1(), 'select public.registrar_resultado($1, $2::jsonb) g', [partidoPropio, GANA_LOCAL]);
  assert.ok(['LOCAL', 'VISITANTE'].includes(r.rows[0].g));
  assert.equal((await f.rows(M1(), 'select estado from partido where id = $1', [partidoPropio]))[0].estado, 'JUGADO');
  assert.equal((await f.rows(M1(), 'select 1 from set_partido where partido_id = $1', [partidoPropio])).length, 2);
});

test('tras jugar el partido de liga ya no puede reescribir el resultado', async () => {
  await f.falla(M1(), 'select public.registrar_resultado($1, $2::jsonb)', /no puedes/i, [partidoPropio, GANA_LOCAL]);
});

test('el resultado del partido de liga queda confirmado por quien lo registra y lo confirma el rival', async () => {
  const c = await f.rows(M1(), 'select total, confirmados, yo_juego, yo_confirmado from v_confirmaciones where ref_id = $1', [partidoPropio]);
  assert.equal(Number(c[0].confirmados), 1);
  assert.equal(c[0].yo_confirmado, true);
  const ps = (await f.rows(M1(), 'select local_id, visitante_id from partido where id=$1', [partidoPropio]))[0];
  const rival = [ps.local_id, ps.visitante_id].find((x) => x !== p1);
  const quien = (await f.rows(U.admin2, 'select usuario_id from participante_jugador where participante_id = $1', [rival]))[0].usuario_id;
  await f.falla(U.ajeno, 'select public.confirmar_resultado(null, $1)', /jugadores del partido|iniciar|permission/i, [partidoPropio]);
  await f.rpc(quien, 'select public.confirmar_resultado(null, $1)', [partidoPropio]);
  assert.equal(Number((await f.rows(M1(), 'select confirmados from v_confirmaciones where ref_id = $1', [partidoPropio]))[0].confirmados), 2);
});

// ----- Amistosos del grupo -----
test('crea un amistoso del grupo con compañeros; todos los miembros lo ven', async () => {
  const a = await amistoso(M1(), [M1()], [U.miembro2], f.g);
  for (const u of [U.creador, U.admin2, U.miembro2, M1()]) {
    assert.equal((await f.rows(u, 'select 1 from amistoso where id = $1', [a])).length, 1);
  }
  assert.equal((await f.rows(U.ajeno, 'select 1 from amistoso where id = $1', [a])).length, 0);
});

test('un no miembro no puede crear amistosos en el grupo', async () => {
  await f.falla(U.ajeno, `select public.crear_amistoso('PADEL', '{${U.ajeno}}', '{${U.miembro2}}', '${f.g}')`, /no perteneces/i);
});

test('amistoso de grupo con alguien que no es miembro ni amigo se rechaza', async () => {
  await f.falla(M1(), `select public.crear_amistoso('PADEL', '{${M1()}}', '{${U.ajeno}}', '${f.g}')`, /amigos|miembros/i);
});

test('un miembro que no juega ni creó el amistoso no puede registrar su resultado ni puntuarlo', async () => {
  const a = await amistoso(M1(), [M1()], [U.miembro2], f.g);
  const otro = (await f.rows(U.creador, "select 1")) && U.creador; // admin; probamos con un miembro común más abajo
  void otro;
  // miembro2 juega; el tercer miembro común no existe, así que usamos a un nuevo jugador unido al grupo
  const extra = '00000000-0000-0000-0000-0000000000aa';
  await f.db.query("insert into auth.users(id, email) values ($1, 'extra@x.es')", [extra]);
  await f.rpc(extra, 'select public.unirse_a_grupo($1)', [f.codigo]);
  await f.falla(extra, 'select public.registrar_resultado_amistoso($1, $2::jsonb)', /no puedes/i, [a, GANA_LOCAL]);
  await f.falla(extra, 'select public.publicar_marcador($1, null, $2::jsonb)', /no puedes puntuar/i, [a, '{"l":1}']);
  await f.falla(extra, 'select public.confirmar_resultado($1, null)', /jugadores|resultado/i, [a]);
});

test('el administrador sí puede registrar el resultado de cualquier amistoso del grupo', async () => {
  const a = await amistoso(M1(), [M1()], [U.miembro2], f.g);
  const r = await f.rpc(U.admin2, 'select public.registrar_resultado_amistoso($1, $2::jsonb) g', [a, GANA_LOCAL]);
  assert.equal(r.rows[0].g, 'LOCAL');
});

test('marcador en vivo: lo publica un jugador, lo ve el grupo y no un ajeno; se borra con null', async () => {
  const a = await amistoso(M1(), [M1()], [U.miembro2], f.g);
  await f.rpc(M1(), 'select public.publicar_marcador($1, null, $2::jsonb)', [a, '{"sets":[[3,2]]}']);
  assert.equal((await f.rows(U.creador, 'select 1 from marcador_vivo where amistoso_id = $1', [a])).length, 1);
  assert.equal((await f.rows(U.ajeno, 'select 1 from marcador_vivo')).length, 0);
  await f.falla(M1(), 'select public.publicar_marcador($1, null, $2::jsonb)', /no válido/i, [a, '[1]']);
  await f.falla(M1(), 'select public.publicar_marcador(null, null, null)', /indica un partido/i);
  await f.rpc(M1(), 'select public.publicar_marcador($1, null, null)', [a]);
  assert.equal((await f.rows(U.creador, 'select 1 from marcador_vivo where amistoso_id = $1', [a])).length, 0);
});

test('confirmación: antes del resultado falla; el rival confirma; un tercero no', async () => {
  const a = await amistoso(M1(), [M1()], [U.miembro2], f.g);
  await f.falla(U.miembro2, 'select public.confirmar_resultado($1, null)', /sin resultado|a[uú]n no/i, [a]);
  await f.rpc(M1(), 'select public.registrar_resultado_amistoso($1, $2::jsonb)', [a, GANA_LOCAL]);
  await f.falla(U.creador, 'select public.confirmar_resultado($1, null)', /jugadores del partido/i, [a]);
  await f.rpc(U.miembro2, 'select public.confirmar_resultado($1, null)', [a]);
  await f.rpc(U.miembro2, 'select public.confirmar_resultado($1, null)', [a]); // idempotente
  const v = (await f.rows(M1(), 'select total, confirmados from v_confirmaciones where ref_id = $1', [a]))[0];
  assert.deepEqual([Number(v.total), Number(v.confirmados)], [2, 2]);
  await f.falla(M1(), 'select public.confirmar_resultado(null, null)', /indica un partido/i);
});

test('cambiar el resultado reinicia las confirmaciones', async () => {
  const a = await amistoso(M1(), [M1()], [U.miembro2], f.g);
  await f.rpc(M1(), 'select public.registrar_resultado_amistoso($1, $2::jsonb)', [a, GANA_LOCAL]);
  await f.rpc(U.miembro2, 'select public.confirmar_resultado($1, null)', [a]);
  assert.equal(Number((await f.rows(M1(), 'select confirmados from v_confirmaciones where ref_id = $1', [a]))[0].confirmados), 2);
  await f.rpc(U.miembro2, 'select public.registrar_resultado_amistoso($1, $2::jsonb)', [a, '[{"local":3,"visitante":6},{"local":2,"visitante":6}]']);
  assert.equal(Number((await f.rows(M1(), 'select confirmados from v_confirmaciones where ref_id = $1', [a]))[0].confirmados), 1);
});

// Regresión de BUG-001 (corregido en 0025): el patrón '^[LV]{4,800}$' era inválido en PostgreSQL (máx. 255)
test('guardar_puntos guarda la secuencia de puntos de un partido jugado', async () => {
  const a = await amistoso(M1(), [M1()], [U.miembro2], f.g);
  await f.rpc(M1(), 'select public.registrar_resultado_amistoso($1, $2::jsonb)', [a, GANA_LOCAL]);
  await f.rpc(M1(), 'select public.guardar_puntos($1, null, $2)', [a, 'LLLLLLVVVV']);
  const r = (await f.rows(M1(), 'select puntos_local, puntos_visitante from resultado_puntos where amistoso_id=$1', [a]))[0];
  assert.deepEqual([r.puntos_local, r.puntos_visitante], [6, 4]);
});

test('guardar_puntos: valida formato, longitud (4–800), resultado previo y permisos', async () => {
  const a = await amistoso(M1(), [M1()], [U.miembro2], f.g);
  await f.falla(M1(), 'select public.guardar_puntos($1, null, $2)', /a[uú]n no tiene resultado/i, [a, 'LLLLVVVV']);
  await f.rpc(M1(), 'select public.registrar_resultado_amistoso($1, $2::jsonb)', [a, GANA_LOCAL]);
  for (const mal of ['XYZ', 'LV', 'LLLX', 'llll', 'L'.repeat(801)]) {
    await f.falla(M1(), 'select public.guardar_puntos($1, null, $2)', /formato/i, [a, mal]);
  }
  await f.falla(U.ajeno, 'select public.guardar_puntos($1, null, $2)', /no puedes/i, [a, 'LLLLVVVV']);
  await f.rpc(M1(), 'select public.guardar_puntos($1, null, $2)', [a, 'L'.repeat(800)]); // límite superior
  await f.rpc(U.miembro2, 'select public.guardar_puntos($1, null, $2)', [a, 'LLLL']); // límite inferior, reescribe
  assert.equal((await f.rows(M1(), 'select count(*)::int n from resultado_puntos where amistoso_id=$1', [a]))[0].n, 1);
});

test('los puntos guardados se borran si cambia el resultado y cuentan en las estadísticas confirmadas', async () => {
  const a = await amistoso(M1(), [M1()], [U.miembro2], f.g);
  await f.rpc(M1(), 'select public.registrar_resultado_amistoso($1, $2::jsonb)', [a, GANA_LOCAL]);
  await f.rpc(M1(), 'select public.guardar_puntos($1, null, $2)', [a, 'LLLLLLVVVV']);
  await f.rpc(U.miembro2, 'select public.confirmar_resultado($1, null)', [a]);
  const est = (await f.rows(M1(), 'select partidos_con_puntos, puntos_ganados, puntos_perdidos from public.estadisticas_mias()'))[0];
  assert.ok(Number(est.partidos_con_puntos) >= 1);
  await f.rpc(U.miembro2, 'select public.registrar_resultado_amistoso($1, $2::jsonb)', [a, '[{"local":3,"visitante":6},{"local":2,"visitante":6}]']);
  assert.equal((await f.rows(M1(), 'select 1 from resultado_puntos where amistoso_id=$1', [a])).length, 0);
});

test('ranking y estadísticas del grupo: visibles para el miembro, no para un ajeno', async () => {
  assert.ok((await f.rows(M1(), 'select * from public.ranking_grupo($1)', [f.g])).length >= 4);
  assert.ok((await f.rows(M1(), 'select * from public.estadisticas_grupo($1)', [f.g])).length >= 4);
  await f.falla(U.ajeno, 'select * from public.ranking_grupo($1)', /no perteneces/i, [f.g]);
  await f.falla(U.ajeno, 'select * from public.estadisticas_grupo($1)', /no perteneces/i, [f.g]);
});

test('el creador de un amistoso ya jugado y confirmado NO puede borrarlo directamente', async () => {
  const a = await amistoso(M1(), [M1()], [U.miembro2], f.g);
  await f.rpc(M1(), 'select public.registrar_resultado_amistoso($1, $2::jsonb)', [a, GANA_LOCAL]);
  await f.rpc(U.miembro2, 'select public.confirmar_resultado($1, null)', [a]);
  await f.falla(M1(), 'delete from amistoso where id = $1', /autorizaci[oó]n de todos/i, [a]);
  assert.equal((await f.rows(M1(), 'select 1 from amistoso where id = $1', [a])).length, 1);
});

test('el miembro puede salir del grupo y deja de ver sus datos', async () => {
  await f.rpc(U.miembro2, 'select public.salir_de_grupo($1)', [f.g]);
  assert.equal((await f.rows(U.miembro2, 'select 1 from grupo where id = $1', [f.g])).length, 0);
  assert.equal((await f.rows(U.miembro2, 'select 1 from liga')).length, 0);
  assert.equal((await f.rows(U.miembro2, 'select 1 from partido')).length, 0);
  // Sigue viendo los amistosos en los que es jugador, pero no los del resto del grupo.
  const aj = await f.rows(U.miembro2, 'select a.id, exists (select 1 from amistoso_jugador j where j.amistoso_id = a.id and j.usuario_id = $1) as juega from amistoso a', [U.miembro2]);
  assert.ok(aj.every((x) => x.juega));
  await f.falla(U.miembro2, 'select * from public.ranking_grupo($1)', /no perteneces/i, [f.g]);
});
