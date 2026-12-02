// REGLAS (0028–0029): borrado de partidos con resultado solo con autorización de todos los jugadores,
// y confirmación automática del resultado a las 24 horas.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { montar, U, GANA_LOCAL } from './fixture.js';

let f;
before(async () => { f = await montar(); });

const amistoso = (uid, local, visit, grupo = f.g) => f.rpc(uid,
  'select public.crear_amistoso(p_deporte => \'PADEL\', p_local => $1::uuid[], p_visitante => $2::uuid[], p_grupo => $3::uuid) as id',
  [`{${local.join(',')}}`, `{${visit.join(',')}}`, grupo]).then((r) => r.rows[0].id);
const registrar = (uid, a, sets = GANA_LOCAL) => f.rpc(uid, 'select public.registrar_resultado_amistoso($1, $2::jsonb)', [a, sets]);
const jugado = async (local = [U.miembro1], visit = [U.miembro2], quien = U.miembro1) => {
  const a = await amistoso(quien, local, visit);
  await registrar(quien, a);
  return a;
};
const autorizar = (uid, a) => f.rpc(uid, 'select public.autorizar_borrado($1, null) as ok', [a]).then((r) => r.rows[0].ok);
const existe = async (a) => (await f.db.query('select 1 from amistoso where id=$1', [a])).rows.length === 1;
const NO_DIRECTO = /autorizaci[oó]n de todos/i;

// ---------------- Borrado de amistosos con resultado ----------------
test('un amistoso registrado no se borra directamente: ni su creador, ni un admin, ni el creador del grupo', async () => {
  const a = await jugado();
  // Creador del amistoso y admins: el trigger lo impide con un error.
  for (const quien of [U.miembro1, U.admin2, U.creador]) {
    await f.falla(quien, 'delete from amistoso where id=$1', NO_DIRECTO, [a]);
  }
  // El rival (ni creador ni admin) ni siquiera tiene permiso de borrado: 0 filas.
  assert.equal((await f.rpc(U.miembro2, 'delete from amistoso where id=$1', [a])).affectedRows, 0);
  assert.ok(await existe(a));
});

test('un amistoso sin resultado se sigue borrando directamente (creador o admin)', async () => {
  const a = await amistoso(U.miembro1, [U.miembro1], [U.miembro2]);
  assert.equal((await f.rpc(U.miembro1, 'delete from amistoso where id=$1', [a])).affectedRows, 1);
  const b = await amistoso(U.miembro1, [U.miembro1], [U.miembro2]);
  assert.equal((await f.rpc(U.admin2, 'delete from amistoso where id=$1', [b])).affectedRows, 1);
});

test('autorizar_borrado: solo jugadores del partido, solo con resultado y con sesión', async () => {
  const sin = await amistoso(U.miembro1, [U.miembro1], [U.miembro2]);
  await f.falla(U.miembro1, 'select public.autorizar_borrado($1, null)', /no tiene resultado/i, [sin]);
  const a = await jugado();
  await f.falla(U.admin2, 'select public.autorizar_borrado($1, null)', /solo los jugadores/i, [a]);
  await f.falla(U.creador, 'select public.autorizar_borrado($1, null)', /solo los jugadores/i, [a]);
  await f.falla(U.ajeno, 'select public.autorizar_borrado($1, null)', /solo los jugadores/i, [a]);
  await f.falla(U.miembro1, 'select public.autorizar_borrado(null, null)', /indica un partido/i);
  await f.falla(U.miembro1, 'select public.autorizar_borrado($1, null)', /no encontrado/i, [U.ajeno]);
});

test('los dos equipos deben autorizar: con una sola autorización el partido sigue existiendo', async () => {
  const a = await jugado();
  assert.equal(await autorizar(U.miembro1, a), false);
  assert.ok(await existe(a));
  await f.falla(U.miembro1, 'delete from amistoso where id=$1', NO_DIRECTO, [a]);
  // Autorizar dos veces no cuenta doble.
  assert.equal(await autorizar(U.miembro1, a), false);
  assert.ok(await existe(a));
  // El rival autoriza → se borra.
  assert.equal(await autorizar(U.miembro2, a), true);
  assert.ok(!(await existe(a)));
  assert.equal((await f.db.query('select 1 from borrado_autorizacion where amistoso_id=$1', [a])).rows.length, 0);
});

test('las autorizaciones solo las ven los jugadores del partido; no se pueden escribir directamente', async () => {
  const a = await jugado();
  await autorizar(U.miembro1, a);
  assert.equal((await f.rows(U.miembro2, 'select 1 from borrado_autorizacion where amistoso_id=$1', [a])).length, 1);
  assert.equal((await f.rows(U.creador, 'select 1 from borrado_autorizacion')).length, 0, 'un miembro que no juega no las ve');
  await f.falla(U.miembro2, `insert into borrado_autorizacion(amistoso_id, usuario_id) values ('${a}', '${U.miembro2}')`, /permission denied/i);
  await f.falla(U.miembro2, 'delete from borrado_autorizacion', /permission denied/i);
});

test('dobles: hacen falta las autorizaciones de los 4 jugadores', async () => {
  const a = await amistoso(U.creador, [U.creador, U.admin2], [U.miembro1, U.miembro2]);
  await registrar(U.creador, a);
  assert.equal(await autorizar(U.creador, a), false);
  assert.equal(await autorizar(U.admin2, a), false);   // su equipo completo no basta
  assert.equal(await autorizar(U.miembro1, a), false);
  assert.ok(await existe(a));
  assert.equal(await autorizar(U.miembro2, a), true);
  assert.ok(!(await existe(a)));
});

test('se puede retirar la propia autorización antes de que se complete', async () => {
  const a = await jugado();
  await autorizar(U.miembro1, a);
  await f.rpc(U.miembro1, 'select public.retirar_autorizacion_borrado($1, null)', [a]);
  assert.equal(await autorizar(U.miembro2, a), false, 'ya no están las dos autorizaciones');
  assert.ok(await existe(a));
  await f.falla(U.miembro1, 'select public.retirar_autorizacion_borrado(null, null)', /indica un partido/i);
});

test('cambiar el resultado anula las autorizaciones de borrado ya dadas', async () => {
  const a = await jugado();
  await autorizar(U.miembro1, a);
  await registrar(U.miembro2, a, '[{"local":3,"visitante":6},{"local":2,"visitante":6}]');
  assert.equal((await f.db.query('select 1 from borrado_autorizacion where amistoso_id=$1', [a])).rows.length, 0);
  assert.equal(await autorizar(U.miembro2, a), false);
  assert.ok(await existe(a));
});

test('el borrado en cascada del grupo (solo su creador) sí arrastra los partidos registrados', async () => {
  const gid = (await f.rpc(U.admin2, "select public.crear_grupo('Cascada') as id")).rows[0].id;
  const cod = (await f.rows(U.admin2, 'select codigo_invitacion c from grupo where id=$1', [gid]))[0].c;
  await f.rpc(U.miembro1, 'select public.unirse_a_grupo($1)', [cod]);
  const a = await amistoso(U.admin2, [U.admin2], [U.miembro1], gid);
  await registrar(U.admin2, a);
  await f.falla(U.admin2, 'delete from amistoso where id=$1', NO_DIRECTO, [a]);
  assert.equal((await f.rpc(U.miembro1, 'delete from amistoso where id=$1', [a])).affectedRows, 0);
  assert.equal((await f.rpc(U.miembro1, 'delete from grupo where id=$1', [gid])).affectedRows, 0);
  assert.equal((await f.rpc(U.admin2, 'delete from grupo where id=$1', [gid])).affectedRows, 1);
  assert.ok(!(await existe(a)));
});

test('el mantenimiento sin usuario (service_role) puede borrar siempre', async () => {
  const a = await jugado();
  await f.db.query('delete from amistoso where id=$1', [a]);
  assert.ok(!(await existe(a)));
});

// ---------------- Partidos de liga ----------------
let liga, partido;
test('partido de liga registrado: no se borra solo, ni borrando la liga; con la autorización de los dos equipos sí', async () => {
  liga = (await f.rpc(U.admin2, "insert into liga(grupo_id, nombre, deporte, creado_por) values ($1, 'Liga borrado', 'PADEL', $2) returning id", [f.g, U.admin2])).rows[0].id;
  for (const [n, u] of [['M1', U.miembro1], ['M2', U.miembro2]]) {
    const p = (await f.rpc(U.admin2, 'insert into participante(liga_id, nombre) values ($1, $2) returning id', [liga, n])).rows[0].id;
    await f.rpc(U.admin2, 'insert into participante_jugador(participante_id, liga_id, usuario_id) values ($1, $2, $3)', [p, liga, u]);
  }
  await f.rpc(U.admin2, 'select public.generar_calendario($1)', [liga]);
  partido = (await f.rows(U.admin2, 'select id from partido where liga_id=$1', [liga]))[0].id;

  // Sin resultado se puede borrar por la vía normal (se vuelve a crear después para la prueba).
  await f.rpc(U.admin2, 'select public.registrar_resultado($1, $2::jsonb)', [partido, GANA_LOCAL]);
  await f.falla(U.admin2, 'delete from partido where id=$1', NO_DIRECTO, [partido]);
  await f.falla(U.admin2, 'delete from liga where id=$1', /partidos con resultado/i, [liga]);
  assert.equal((await f.rows(U.admin2, 'select 1 from partido where id=$1', [partido])).length, 1);

  await f.falla(U.admin2, 'select public.autorizar_borrado(null, $1)', /solo los jugadores/i, [partido]);
  assert.equal((await f.rpc(U.miembro1, 'select public.autorizar_borrado(null, $1) ok', [partido])).rows[0].ok, false);
  assert.equal((await f.rows(U.admin2, 'select 1 from partido where id=$1', [partido])).length, 1);
  assert.equal((await f.rpc(U.miembro2, 'select public.autorizar_borrado(null, $1) ok', [partido])).rows[0].ok, true);
  assert.equal((await f.rows(U.admin2, 'select 1 from partido where id=$1', [partido])).length, 0);
  // Ya sin partidos con resultado, la liga se puede borrar.
  assert.equal((await f.rpc(U.admin2, 'delete from liga where id=$1', [liga])).affectedRows, 1);
});

test('una liga sin partidos con resultado se borra como siempre', async () => {
  const l = (await f.rpc(U.admin2, "insert into liga(grupo_id, nombre, deporte, creado_por) values ($1, 'Vacía', 'PADEL', $2) returning id", [f.g, U.admin2])).rows[0].id;
  assert.equal((await f.rpc(U.admin2, 'delete from liga where id=$1', [l])).affectedRows, 1);
});

// ---------------- Confirmación automática a las 24 horas ----------------
const conf = async (uid, a) => (await f.rows(uid, 'select total, confirmados, confirmado, confirma_hasta from v_confirmaciones where ref_id=$1', [a]))[0];
const ranking = async (uid, g = f.g) => Object.fromEntries((await f.rows(uid, 'select usuario_id, jugados, ganados from public.ranking_grupo($1)', [g])).map((r) => [r.usuario_id, [Number(r.jugados), Number(r.ganados)]]));
const retrasar = (tabla, id, horas) => f.db.query(`update ${tabla} set resultado_at = now() - ($2 || ' hours')::interval where id = $1`, [id, String(horas)]);

test('sin confirmar y dentro de plazo: no cuenta en el ranking y la vista indica cuándo vence', async () => {
  const g = (await f.rpc(U.creador, "select public.crear_grupo('Plazos') as id")).rows[0].id;
  const cod = (await f.rows(U.creador, 'select codigo_invitacion c from grupo where id=$1', [g]))[0].c;
  for (const u of [U.miembro1, U.miembro2]) await f.rpc(u, 'select public.unirse_a_grupo($1)', [cod]);
  f.gp = g;
  const a = await amistoso(U.miembro1, [U.miembro1], [U.miembro2], g);
  await registrar(U.miembro1, a);
  f.ap = a;
  const c = await conf(U.miembro1, a);
  assert.equal(Number(c.confirmados), 1);
  assert.equal(c.confirmado, false);
  const horas = (new Date(c.confirma_hasta) - Date.now()) / 3600000;
  assert.ok(horas > 23.9 && horas <= 24.01, `vence en ~24 h (${horas})`);
  assert.deepEqual((await ranking(U.miembro1, g))[U.miembro1], [0, 0]);
  await retrasar('amistoso', a, 23);
  assert.equal((await conf(U.miembro1, a)).confirmado, false, 'a las 23 h todavía no');
  assert.deepEqual((await ranking(U.miembro1, g))[U.miembro1], [0, 0]);
});

test('pasadas 24 horas sin que el rival confirme, el resultado queda confirmado automáticamente', async () => {
  await retrasar('amistoso', f.ap, 25);
  const c = await conf(U.miembro2, f.ap);
  assert.equal(c.confirmado, true);
  assert.equal(Number(c.confirmados), 1, 'el recuento real de confirmaciones no se falsea');
  const r = await ranking(U.miembro2, f.gp);
  assert.deepEqual(r[U.miembro1], [1, 1]);
  assert.deepEqual(r[U.miembro2], [1, 0]);
  const est = (await f.rows(U.miembro1, 'select partidos, ganados from public.estadisticas_mias()'))[0];
  assert.equal(Number(est.partidos), 1);
  assert.equal(Number(est.ganados), 1);
});

test('los jugadores no pueden adelantar ni retrasar el reloj (resultado_at no es escribible)', async () => {
  await f.falla(U.miembro1, 'update amistoso set resultado_at = now() - interval \'30 hours\' where id=$1', /permission denied/i, [f.ap]);
  await f.falla(U.admin2, 'update partido set resultado_at = now() where true', /permission denied/i);
});

test('registrar un resultado distinto reinicia el plazo y vuelve a quedar sin confirmar', async () => {
  await registrar(U.miembro2, f.ap, '[{"local":3,"visitante":6},{"local":2,"visitante":6}]');
  const c = await conf(U.miembro2, f.ap);
  assert.equal(c.confirmado, false);
  assert.equal(Number(c.confirmados), 1);
  assert.deepEqual((await ranking(U.miembro1, f.gp))[U.miembro1], [0, 0]);
});

test('si todos confirman antes de las 24 h queda confirmado de inmediato', async () => {
  await f.rpc(U.miembro1, 'select public.confirmar_resultado($1, null)', [f.ap]);
  const c = await conf(U.miembro1, f.ap);
  assert.equal(c.confirmado, true);
  assert.equal(Number(c.confirmados), 2);
});

test('partido de liga: también se confirma solo a las 24 horas', async () => {
  const l = (await f.rpc(U.admin2, "insert into liga(grupo_id, nombre, deporte, creado_por) values ($1, 'Liga plazos', 'PADEL', $2) returning id", [f.g, U.admin2])).rows[0].id;
  for (const [n, u] of [['A', U.miembro1], ['B', U.miembro2]]) {
    const p = (await f.rpc(U.admin2, 'insert into participante(liga_id, nombre) values ($1, $2) returning id', [l, n])).rows[0].id;
    await f.rpc(U.admin2, 'insert into participante_jugador(participante_id, liga_id, usuario_id) values ($1, $2, $3)', [p, l, u]);
  }
  await f.rpc(U.admin2, 'select public.generar_calendario($1)', [l]);
  const pa = (await f.rows(U.admin2, 'select id from partido where liga_id=$1', [l]))[0].id;
  await f.rpc(U.miembro1, 'select public.registrar_resultado($1, $2::jsonb)', [pa, GANA_LOCAL]);
  const antes = await ranking(U.miembro1);
  assert.equal((await conf(U.miembro1, pa)).confirmado, false);
  await retrasar('partido', pa, 25);
  assert.equal((await conf(U.miembro2, pa)).confirmado, true);
  const despues = await ranking(U.miembro1);
  assert.equal(despues[U.miembro1][0], antes[U.miembro1][0] + 1);
  assert.equal(despues[U.miembro2][0], antes[U.miembro2][0] + 1);
});

// ---------------- Avisos del borrado autorizado (0030) ----------------
const avisos = (uid) => f.rows(uid, "select titulo, cuerpo, datos from notificacion where tipo = 'borrado_partido' order by created_at");

test('al autorizar el borrado se avisa a los rivales con el recuento, no a quien autoriza ni a quien no juega', async () => {
  const a = await jugado([U.miembro1], [U.miembro2], U.miembro1);
  const antesRival = (await avisos(U.miembro2)).length;
  const antesAutor = (await avisos(U.miembro1)).length;
  const antesAjeno = (await avisos(U.creador)).length;
  await autorizar(U.miembro1, a);
  const rival = await avisos(U.miembro2);
  assert.equal(rival.length, antesRival + 1);
  const ultimo = rival[rival.length - 1];
  assert.match(ultimo.titulo, /borrado de partido autorizado/i);
  assert.match(ultimo.cuerpo, /miembro1 ha autorizado borrar/);
  assert.match(ultimo.cuerpo, /\(1\/2\)/);
  assert.equal(ultimo.datos.amistoso_id, a);
  assert.equal(ultimo.datos.ruta, 'amistoso');
  assert.equal((await avisos(U.miembro1)).length, antesAutor, 'quien autoriza no se avisa a sí mismo');
  assert.equal((await avisos(U.creador)).length, antesAjeno, 'quien no juega este partido no recibe avisos');
});

test('volver a autorizar lo ya autorizado no duplica el aviso', async () => {
  const a = await jugado([U.miembro1], [U.miembro2], U.miembro1);
  const antes = (await avisos(U.miembro2)).length;
  await autorizar(U.miembro1, a);
  await autorizar(U.miembro1, a);
  assert.equal((await avisos(U.miembro2)).length, antes + 1);
});

test('dobles: cada autorización avisa a los otros tres jugadores', async () => {
  const a = await amistoso(U.creador, [U.creador, U.admin2], [U.miembro1, U.miembro2]);
  await registrar(U.creador, a);
  const antes = {};
  for (const u of [U.creador, U.admin2, U.miembro1, U.miembro2]) antes[u] = (await avisos(u)).length;
  await autorizar(U.admin2, a);
  assert.equal((await avisos(U.admin2)).length, antes[U.admin2]);
  for (const u of [U.creador, U.miembro1, U.miembro2]) assert.equal((await avisos(u)).length, antes[u] + 1);
  await autorizar(U.miembro1, a);
  const c = await avisos(U.creador);
  assert.match(c[c.length - 1].cuerpo, /\(2\/4\)/);
});

test('al completarse el borrado se avisa a los demás de que el partido se ha borrado', async () => {
  const a = await jugado([U.miembro1], [U.miembro2], U.miembro1);
  await autorizar(U.miembro1, a);
  const antes = (await avisos(U.miembro1)).length;
  await autorizar(U.miembro2, a);
  assert.ok(!(await existe(a)));
  const aMiembro1 = await avisos(U.miembro1);
  assert.equal(aMiembro1.length, antes + 1);
  assert.equal(aMiembro1[aMiembro1.length - 1].titulo, 'Partido borrado');
  const aMiembro2 = await avisos(U.miembro2);
  assert.notEqual(aMiembro2[aMiembro2.length - 1].titulo, 'Partido borrado', 'quien lo completa no se avisa a sí mismo');
});

test('los avisos respetan las preferencias: tipo silenciado o notificaciones desactivadas', async () => {
  await f.rpc(U.miembro2, "insert into notificacion_preferencia(usuario_id, tipo, app, email) values ($1, 'borrado_partido', false, false)", [U.miembro2]);
  const a = await jugado([U.miembro1], [U.miembro2], U.miembro1);
  const antes = (await avisos(U.miembro2)).length;
  await autorizar(U.miembro1, a);
  assert.equal((await avisos(U.miembro2)).length, antes, 'tipo silenciado');
  await f.rpc(U.miembro2, "update perfil set notificaciones=false where id=$1", [U.miembro2]);
  await f.rpc(U.miembro2, "update notificacion_preferencia set app=true, email=true where usuario_id=$1", [U.miembro2]);
  const b = await jugado([U.miembro1], [U.miembro2], U.miembro1);
  await autorizar(U.miembro1, b);
  assert.equal((await avisos(U.miembro2)).length, antes, "notificaciones desactivadas");
  await f.rpc(U.miembro2, "update perfil set notificaciones=true where id=$1", [U.miembro2]);
  const c = await jugado([U.miembro1], [U.miembro2], U.miembro1);
  await autorizar(U.miembro1, c);
  assert.equal((await avisos(U.miembro2)).length, antes + 1, "al reactivar el tipo vuelve a avisar");
});

test('partido de liga: se avisa a los jugadores del partido al autorizar y al borrarse', async () => {
  const l = (await f.rpc(U.admin2, "insert into liga(grupo_id, nombre, deporte, creado_por) values ($1, 'Liga avisos', 'PADEL', $2) returning id", [f.g, U.admin2])).rows[0].id;
  for (const [n, u] of [['X', U.creador], ['Y', U.admin2]]) {
    const p = (await f.rpc(U.admin2, 'insert into participante(liga_id, nombre) values ($1, $2) returning id', [l, n])).rows[0].id;
    await f.rpc(U.admin2, 'insert into participante_jugador(participante_id, liga_id, usuario_id) values ($1, $2, $3)', [p, l, u]);
  }
  await f.rpc(U.admin2, 'select public.generar_calendario($1)', [l]);
  const pa = (await f.rows(U.admin2, 'select id from partido where liga_id=$1', [l]))[0].id;
  await f.rpc(U.creador, 'select public.registrar_resultado($1, $2::jsonb)', [pa, GANA_LOCAL]);
  const antes = (await avisos(U.admin2)).length;
  await f.rpc(U.creador, 'select public.autorizar_borrado(null, $1)', [pa]);
  const r = await avisos(U.admin2);
  assert.equal(r.length, antes + 1);
  assert.equal(r[r.length - 1].datos.partido_id, pa);
  assert.equal(r[r.length - 1].datos.ruta, 'partido');
  await f.rpc(U.admin2, 'select public.autorizar_borrado(null, $1)', [pa]);
  const c = await avisos(U.creador);
  assert.equal(c[c.length - 1].titulo, 'Partido borrado');
});
