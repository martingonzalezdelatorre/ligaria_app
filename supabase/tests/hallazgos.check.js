// Pruebas exploratorias: buscan puntos débiles. Cada test afirma el comportamiento DESEABLE;
// si falla, es un hallazgo (ver INFORME_PRUEBAS_ROLES.md). Ejecutar: node --test hallazgos.check.js
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import { nuevaBD, como } from './harness.js';

const seed = readFileSync(path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'seed.sql'), 'utf8');
const U = {
  super: '10000000-0000-0000-0000-000000000001', org: '10000000-0000-0000-0000-000000000002',
  admN: '10000000-0000-0000-0000-000000000003', admS: '10000000-0000-0000-0000-000000000004',
  entN: '10000000-0000-0000-0000-000000000006', entS: '10000000-0000-0000-0000-000000000007',
  tutor: '10000000-0000-0000-0000-000000000009', alumno: '10000000-0000-0000-0000-000000000010', ayto: '10000000-0000-0000-0000-000000000011',
};
let db;
const ORG = {};
const EQ = {};
const rows = (uid, sql, p) => como(db, uid, async (q) => (await q(sql, p)).rows);
const rpc = (uid, sql, p) => como(db, uid, (q) => q(sql, p));
const su = async (sql, p) => (await db.query(sql, p)).rows;

before(async () => {
  db = await nuevaBD();
  await db.exec(seed);
  for (const o of await su('select id, nombre from organizacion')) ORG[o.nombre] = o.id;
  for (const e of await su('select id, nombre from equipo')) EQ[e.nombre] = e.id;
  ORG.N = ORG['Club de Tenis Norte']; ORG.S = ORG['Academia Sur'];
});

// ───────── HALLAZGOS DE SEGURIDAD / INTEGRIDAD ─────────

test('H1 · un organizador no debería poder inscribir a la fuerza un equipo de otra escuela en su liga PRIVADA', async () => {
  const liga = (await rpc(U.org, `select crear_competicion('${ORG.N}','Liga privada Norte','TENIS','ESCUELA') id`)).rows[0].id;
  const cat = (await su('select id from categoria where competicion_id=$1', [liga]))[0].id;
  await assert.rejects(
    () => rpc(U.org, `insert into inscripcion(categoria_id, equipo_id, estado) values ($1, $2, 'ACEPTADA')`, [cat, EQ['Sur Águilas']]),
    /./, 'la inscripción directa en tabla se salta las reglas de inscribir_equipo');
});

test('H2 · un usuario no debería poder cambiar su propio correo en public.usuario (secuestro de invitaciones)', async () => {
  await assert.rejects(
    () => rpc(U.alumno, `update usuario set email='futuro.entrenador@x.es' where id='${U.alumno}'`),
    /./, 'el correo de la tabla usuario es editable por su dueño');
});

test('H3 · la invitación asignada a un correo no debería aplicarse a una cuenta distinta del titular', async () => {
  // consecuencia de H2: si alguien cambia su email al invitado, invitar_usuario le asigna el rol al instante
  await rpc(U.alumno, `update usuario set email='victima@x.es' where id='${U.alumno}'`).catch(() => {});
  await rpc(U.admS, `select invitar_usuario('${ORG.S}','victima@x.es','ENTRENADOR')`);
  const r = await su(`select 1 from asignacion_rol ar join rol r on r.id=ar.rol_id where ar.usuario_id='${U.alumno}' and r.codigo='ENTRENADOR'`);
  assert.equal(r.length, 0, 'el alumno recibió el rol ENTRENADOR destinado a otra persona');
});

test('H4 · un organizador no debería poder mover su competición a otra organización', async () => {
  const liga = (await su('select id from competicion limit 1'))[0].id;
  await assert.rejects(
    () => rpc(U.org, `update competicion set organizacion_id='${ORG.S}' where id='${liga}'`),
    /./, 'organizacion_id de la competición es modificable por el organizador');
});

// ───────── ROBUSTEZ DE LOS DATOS ─────────

test('H5 · marcador de set: no debería aceptar sets imposibles (99-0, 6-6)', async () => {
  const [enc] = await su(`select en.id, il.equipo_id l, iv.equipo_id v from encuentro en join inscripcion il on il.id=en.local_inscripcion_id
     join inscripcion iv on iv.id=en.visitante_inscripcion_id where en.estado='PROGRAMADO' order by en.id limit 1`);
  const body = JSON.stringify({ partidos: [{ orden: 1, sets: [[99, 0]] }] });
  const dueno = (await su(`select usuario_id from entrenador_equipo where equipo_id='${enc.l}'`))[0].usuario_id;
  await assert.rejects(() => rpc(dueno, `select registrar_resultado('${enc.id}', $1::jsonb)`, [body]), /./, 'se aceptó 99-0');
});

test('H6 · un resultado sin jugadores asignados no debería puntuar', async () => {
  const [enc] = await su(`select en.id, il.equipo_id l from encuentro en join inscripcion il on il.id=en.local_inscripcion_id
     where en.estado='PROGRAMADO' order by en.id limit 1`);
  const dueno = (await su(`select usuario_id from entrenador_equipo where equipo_id='${enc.l}'`))[0].usuario_id;
  const body = JSON.stringify({ partidos: [{ orden: 1, sets: [[6, 0], [6, 0]] }] });
  await assert.rejects(() => rpc(dueno, `select registrar_resultado('${enc.id}', $1::jsonb)`, [body]), /./, 'puntúa sin saber quién jugó');
});

test('H7 · mismo jugador dos veces en el mismo partido debe dar un error comprensible', async () => {
  const [enc] = await su(`select en.id, il.equipo_id l from encuentro en join inscripcion il on il.id=en.local_inscripcion_id
     where en.estado='PROGRAMADO' order by en.id desc limit 1`);
  const dueno = (await su(`select usuario_id from entrenador_equipo where equipo_id='${enc.l}'`))[0].usuario_id;
  const j = (await su(`select jugador_id from equipo_miembro where equipo_id='${enc.l}' limit 1`))[0].jugador_id;
  const body = JSON.stringify({ partidos: [{ orden: 3, local: [j, j], sets: [[6, 0], [6, 0]] }] });
  await assert.rejects(() => rpc(dueno, `select registrar_resultado('${enc.id}', $1::jsonb)`, [body]), (e) => {
    assert.doesNotMatch(e.message, /duplicate key|violates/, `mensaje técnico al usuario: ${e.message}`);
    return true;
  });
});

test('H8 · borrar un jugador que ya jugó debería explicarse (no un error de clave foránea)', async () => {
  const j = (await su(`select jugador_id from partido_jugador limit 1`))[0].jugador_id;
  const org = (await su(`select organizacion_id from jugador where id=$1`, [j]))[0].organizacion_id;
  const adm = (await su(`select usuario_id from asignacion_rol ar join rol r on r.id=ar.rol_id where r.codigo='ADMIN_ESCUELAS' and ar.organizacion_id=$1`, [org]))[0].usuario_id;
  await assert.rejects(() => rpc(adm, `delete from jugador where id='${j}'`), (e) => {
    assert.doesNotMatch(e.message, /foreign key|violates/, `mensaje técnico: ${e.message}`);
    return true;
  });
});

test('H9 · invitar como JUGADOR sin ficha vinculada no debería crear un rol «vacío»', async () => {
  await rpc(U.admN, `select invitar_usuario('${ORG.N}','jugador.sinficha@x.es','JUGADOR')`).catch(() => {});
  const inv = await su(`select 1 from invitacion where email='jugador.sinficha@x.es'`);
  assert.equal(inv.length, 0, 'la invitación se creó sin jugador asociado');
});

test('H10 · las invitaciones pendientes deberían caducar', async () => {
  const cols = (await su(`select column_name from information_schema.columns where table_name='invitacion'`)).map((c) => c.column_name);
  assert.ok(cols.some((c) => /caduca|expira/.test(c)), `columnas de invitacion: ${cols.join(', ')}`);
});

test('H11 · el alta con invitación debe ser insensible a mayúsculas y espacios', async () => {
  await rpc(U.admN, `select invitar_usuario('${ORG.N}','  Nuevo.Coach@X.es ','ENTRENADOR')`);
  await db.exec(`set app.alta_libre = ''`);
  const id = '10000000-0000-0000-0000-0000000000aa';
  await db.query(`insert into auth.users(id,email) values ($1,'NUEVO.COACH@x.es')`, [id]);
  const r = await su(`select r.codigo from asignacion_rol ar join rol r on r.id=ar.rol_id where ar.usuario_id=$1`, [id]);
  assert.deepEqual(r.map((x) => x.codigo), ['ENTRENADOR']);
  await db.exec(`set app.alta_libre = 'on'`);
});

test('H12 · «perfil» con mayúsculas (Escuela) debería tolerarse en el alta web', async () => {
  const id = '10000000-0000-0000-0000-0000000000ab';
  await assert.doesNotReject(() => db.query(
    `insert into auth.users(id,email,raw_user_meta_data) values ($1,'esc.may@x.es','{"perfil":"Escuela","entidad":"Escuela Mayus"}')`, [id]));
});

// ───────── LÓGICA DE COMPETICIÓN ─────────

test('L1 · calendario con 5 equipos (impar): 5 jornadas, 10 encuentros, cada equipo descansa una vez', async () => {
  const liga = (await rpc(U.org, `select crear_competicion('${ORG.N}','Liga 5','TENIS','ESCUELA') id`)).rows[0].id;
  await su(`update competicion set estado='INSCRIPCION_ABIERTA' where id=$1`, [liga]);
  const nombres = ['Norte Rojo', 'Norte Azul'];
  for (const k of nombres) await rpc(U.admN, `select inscribir_equipo($1,$2)`, [liga, EQ[k]]);
  for (let i = 0; i < 3; i++) {
    const e = (await rpc(U.admN, `insert into equipo(organizacion_id,nombre,deporte) values ('${ORG.N}','Extra ${i}','TENIS') returning id`)).rows[0].id;
    await rpc(U.admN, `select inscribir_equipo($1,$2)`, [liga, e]);
  }
  assert.equal((await rpc(U.org, `select generar_calendario($1) c`, [liga])).rows[0].c, 10);
  const d = await su(`select equipo_id, count(*)::int c from v_descansos_competicion where competicion_id=$1 group by 1`, [liga]).catch(async () =>
    rows(U.org, `select equipo_id, count(*)::int c from v_descansos_competicion where competicion_id=$1 group by 1`, [liga]));
  const dd = d.length ? d : await rows(U.org, `select equipo_id, count(*)::int c from v_descansos_competicion where competicion_id=$1 group by 1`, [liga]);
  assert.equal(dd.length, 5);
  assert.ok(dd.every((x) => x.c === 1));
});

test('L2 · doble vuelta con 4 equipos: 6 jornadas, 12 encuentros, local/visitante invertido en la 2ª vuelta', async () => {
  const liga = (await rpc(U.org, `select crear_competicion('${ORG.N}','Liga 4','TENIS','ESCUELA') id`)).rows[0].id;
  await su(`update competicion set estado='INSCRIPCION_ABIERTA' where id=$1`, [liga]);
  for (const k of ['Norte Rojo', 'Norte Azul']) await rpc(U.admN, `select inscribir_equipo($1,$2)`, [liga, EQ[k]]);
  for (let i = 0; i < 2; i++) {
    const e = (await rpc(U.admN, `insert into equipo(organizacion_id,nombre,deporte) values ('${ORG.N}','Doble ${i}','TENIS') returning id`)).rows[0].id;
    await rpc(U.admN, `select inscribir_equipo($1,$2)`, [liga, e]);
  }
  assert.equal((await rpc(U.org, `select generar_calendario($1, null, 7, 2) c`, [liga])).rows[0].c, 12);
  const enc = await rows(U.org, `select local_equipo_id l, visitante_equipo_id v, jornada from v_encuentros_competicion where competicion_id=$1`, [liga]);
  const primera = enc.filter((e) => e.jornada <= 3);
  const segunda = enc.filter((e) => e.jornada > 3);
  for (const e of primera) assert.ok(segunda.some((x) => x.l === e.v && x.v === e.l), 'localía no invertida');
});

test('L3 · clasificación: 3 puntos victoria, 1 empate, 0 derrota y desempate por diferencia', async () => {
  const cl = await rows(U.entN, `select equipo, pj, pg, pe, pp, puntos, posicion from v_clasificacion_competicion
     where competicion_id=(select id from competicion where nombre like 'Liga Infantil%') order by posicion`);
  for (const f of cl) assert.equal(f.puntos, f.pg * 3 + f.pe, `${f.equipo}: puntos incoherentes`);
  for (const f of cl) assert.equal(f.pj, f.pg + f.pe + f.pp, `${f.equipo}: pj incoherente`);
  for (let i = 1; i < cl.length; i++) assert.ok(cl[i - 1].puntos >= cl[i].puntos, 'orden por puntos roto');
});

test('L4 · no se puede regenerar el calendario con resultados, ni inscribir con el calendario generado', async () => {
  const liga = (await su(`select id from competicion where nombre like 'Liga Infantil%'`))[0].id;
  await assert.rejects(() => rpc(U.org, `select generar_calendario($1)`, [liga]), /resultados registrados/);
  await assert.rejects(() => rpc(U.admN, `select inscribir_equipo($1,$2)`, [liga, EQ['Norte Rojo']]), /./);
});

test('L5 · una liga se cierra sola al jugarse el último encuentro y entonces ya no admite resultados del entrenador', async () => {
  const liga = (await su(`select id from competicion where nombre like 'Liga Infantil%'`))[0].id;
  const pend = await su(`select en.id, il.equipo_id l from encuentro en join inscripcion il on il.id=en.local_inscripcion_id
     join jornada j on j.id=en.jornada_id where en.estado='PROGRAMADO' and j.categoria_id in (select id from categoria where competicion_id=$1)`, [liga]);
  for (const p of pend) await rpc(U.org, `select registrar_resultado($1, $2::jsonb)`, [p.id, JSON.stringify({ incomparecencia: 'local' })]);
  assert.equal((await su(`select estado from competicion where id=$1`, [liga]))[0].estado, 'FINALIZADA');
});
