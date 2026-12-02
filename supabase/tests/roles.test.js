// Batería de pruebas por ROL sobre el seed (PGlite). Cada bloque simula a un usuario real del seed
// y comprueba lo que PUEDE y lo que NO PUEDE hacer (RLS, vistas v_* y RPC).
import { test, before, describe } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import { nuevaBD, como } from './harness.js';

const seed = readFileSync(path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'seed.sql'), 'utf8');
const U = {
  super: '10000000-0000-0000-0000-000000000001', org: '10000000-0000-0000-0000-000000000002',
  admN: '10000000-0000-0000-0000-000000000003', admS: '10000000-0000-0000-0000-000000000004', admE: '10000000-0000-0000-0000-000000000005',
  entN: '10000000-0000-0000-0000-000000000006', entS: '10000000-0000-0000-0000-000000000007', entE: '10000000-0000-0000-0000-000000000008',
  tutor: '10000000-0000-0000-0000-000000000009', alumno: '10000000-0000-0000-0000-000000000010', ayto: '10000000-0000-0000-0000-000000000011',
};
let db, LIGA;
const ORG = {};
const EQ = {};
const rows = (uid, sql, p) => como(db, uid, async (q) => (await q(sql, p)).rows);
const n = async (uid, sql, p) => (await rows(uid, sql, p)).length;
const rpc = (uid, sql, p) => como(db, uid, (q) => q(sql, p));
const falla = (uid, sql, re, p) => assert.rejects(() => rpc(uid, sql, p), re);
const su = async (sql, p) => (await db.query(sql, p)).rows;

before(async () => {
  db = await nuevaBD();
  await db.exec(seed);
  LIGA = (await su('select id from competicion'))[0].id;
  for (const o of await su('select id, nombre from organizacion')) ORG[o.nombre] = o.id;
  for (const e of await su('select id, nombre from equipo')) EQ[e.nombre] = e.id;
  ORG.N = ORG['Club de Tenis Norte']; ORG.S = ORG['Academia Sur']; ORG.E = ORG['Escuela Municipal Este']; ORG.AY = ORG['Ayuntamiento de Ejemplo'];
});

// resultado de ejemplo para un encuentro (usa las plantillas reales de los dos equipos)
async function resultado(encId, sets = [[6, 3], [6, 4]]) {
  const [e] = await su(`select il.equipo_id l, iv.equipo_id v from encuentro en
     join inscripcion il on il.id=en.local_inscripcion_id join inscripcion iv on iv.id=en.visitante_inscripcion_id where en.id=$1`, [encId]);
  const ro = async (eq) => (await su('select jugador_id from equipo_miembro where equipo_id=$1 order by jugador_id', [eq])).map((r) => r.jugador_id);
  const l = await ro(e.l);
  const v = await ro(e.v);
  return JSON.stringify({ partidos: [
    { orden: 1, local: [l[0]], visitante: [v[0]], sets },
    { orden: 2, local: [l[1]], visitante: [v[1]], sets },
    { orden: 3, local: [l[2], l[3]], visitante: [v[2], v[3]], sets },
  ] });
}
// solo de la liga del seed (otros bloques crean ligas propias con encuentros programados)
const encuentroProgramado = async () => (await su(`select en.id from encuentro en join jornada j on j.id=en.jornada_id join categoria ca on ca.id=j.categoria_id where ca.competicion_id=$1 and en.estado='PROGRAMADO' order by en.id limit 1`, [LIGA]))[0].id;

// ═══════════════════════════ ROL: ADMINISTRADOR (superadmin) ═══════════════════════════
describe('SUPERADMIN', () => {
  test('pertenencias: un único rol ADMINISTRADOR sin organización', async () => {
    const r = await rows(U.super, 'select rol, organizacion_id from v_mis_pertenencias');
    assert.deepEqual(r, [{ rol: 'ADMINISTRADOR', organizacion_id: null }]);
  });
  test('ve las 4 organizaciones, todos los jugadores, equipos y la liga', async () => {
    assert.equal(await n(U.super, 'select 1 from v_organizaciones_admin'), 4);
    assert.equal(await n(U.super, 'select 1 from jugador'), 25);
    assert.equal(await n(U.super, 'select 1 from equipo'), 6);
    assert.equal(await n(U.super, 'select 1 from v_ligas'), 1);
  });
  test('crea una organización y asigna un administrador por invitación', async () => {
    const o = await rpc(U.super, `insert into organizacion(tipo,nombre,ciudad) values ('ESCUELA','Escuela Nueva','Sevilla') returning id`);
    const id = o.rows[0].id;
    await rpc(U.super, `select invitar_usuario($1,'nuevo.admin@x.es','ADMIN_ESCUELAS')`, [id]);
    assert.equal((await su(`select count(*)::int c from invitacion where organizacion_id=$1`, [id]))[0].c, 1);
    assert.equal((await rows(U.super, 'select 1 from v_organizaciones_admin where administradores=0')).length, 1);
  });
  test('no puede invitar a nadie como ADMINISTRADOR', async () => {
    await falla(U.super, `select invitar_usuario('${ORG.N}','x@x.es','ADMINISTRADOR')`, /rol no invitable/);
  });
  test('ve los usuarios de todas las organizaciones', async () => {
    assert.ok((await n(U.super, 'select 1 from v_usuarios_org')) >= 10);
  });
  test('puede crear competición en cualquier organización', async () => {
    const r = await rpc(U.super, `select crear_competicion('${ORG.S}','Copa Superadmin','PADEL','ENTRE_ESCUELAS') id`);
    assert.ok(r.rows[0].id);
  });
});

// ═══════════════════════════ ROL: ORGANIZADOR_LIGAS (organización Norte) ═══════════════════════════
describe('ORGANIZADOR DE LIGAS', () => {
  test('su área: una sola pertenencia ORGANIZADOR_LIGAS en Norte', async () => {
    const r = await rows(U.org, 'select rol, org_tipo from v_mis_pertenencias');
    assert.deepEqual(r, [{ rol: 'ORGANIZADOR_LIGAS', org_tipo: 'ESCUELA' }]);
  });
  test('ve su liga, el calendario completo (15 encuentros) y la clasificación', async () => {
    assert.equal(await n(U.org, 'select 1 from v_ligas'), 1);
    assert.equal(await n(U.org, `select 1 from v_encuentros_competicion where competicion_id='${LIGA}'`), 15);
    assert.equal(await n(U.org, `select 1 from v_clasificacion_competicion where competicion_id='${LIGA}'`), 6);
  });
  test('ve solo las fichas de su organización (8 jugadores de Norte), no las de otras', async () => {
    assert.equal(await n(U.org, 'select 1 from jugador'), 8);
    assert.equal(await n(U.org, `select 1 from jugador where organizacion_id='${ORG.S}'`), 0);
  });
  test('crea una liga en su organización pero no en otra', async () => {
    await rpc(U.org, `select crear_competicion('${ORG.N}','Liga Verano','TENIS','ESCUELA')`);
    await falla(U.org, `select crear_competicion('${ORG.S}','Intrusa','TENIS','ESCUELA')`, /sin permiso/);
  });
  test('NO puede crear organizaciones, jugadores ni equipos ni invitar usuarios', async () => {
    await falla(U.org, `insert into organizacion(tipo,nombre) values ('ESCUELA','Pirata')`, /row-level security/);
    await falla(U.org, `insert into jugador(organizacion_id,nombre) values ('${ORG.N}','X')`, /row-level security/);
    await falla(U.org, `insert into equipo(organizacion_id,nombre,deporte) values ('${ORG.N}','X','TENIS')`, /row-level security/);
    await falla(U.org, `select invitar_usuario('${ORG.N}','z@x.es','ENTRENADOR')`, /sin permiso/);
  });
  test('NO ve usuarios ni invitaciones de la organización (solo el admin)', async () => {
    assert.equal(await n(U.org, 'select 1 from v_usuarios_org'), 0);
    assert.equal(await n(U.org, 'select 1 from invitacion'), 0);
  });
  test('no puede generar el calendario de una liga ajena', async () => {
    const c = (await rpc(U.ayto, `select crear_competicion('${ORG.AY}','Liga AY','TENIS','MUNICIPAL') id`)).rows[0].id;
    await falla(U.org, `select generar_calendario('${c}')`, /sin permiso/);
  });
});

// ═══════════════════════════ ROL: ORGANIZADOR de AYUNTAMIENTO ═══════════════════════════
describe('AYUNTAMIENTO', () => {
  let liga;
  test('pertenencia de tipo AYUNTAMIENTO', async () => {
    assert.deepEqual(await rows(U.ayto, 'select org_tipo from v_mis_pertenencias'), [{ org_tipo: 'AYUNTAMIENTO' }]);
  });
  test('crea una liga municipal de pádel y la abre a inscripción', async () => {
    liga = (await rpc(U.ayto, `select crear_competicion('${ORG.AY}','Liga Municipal Pádel','PADEL','MUNICIPAL') id`)).rows[0].id;
    await rpc(U.ayto, `update competicion set estado='INSCRIPCION_ABIERTA' where id='${liga}'`);
    assert.ok((await n(U.ayto, `select 1 from v_ligas where id='${liga}'`)) === 1);
  });
  test('una escuela la ve como liga abierta, pero solo admite equipos del mismo deporte', async () => {
    assert.equal(await n(U.admN, `select 1 from v_ligas_abiertas where competicion_id='${liga}'`), 1);
    await falla(U.admN, `select inscribir_equipo('${liga}','${EQ['Norte Rojo']}')`, /deporte/);
  });
  test('dos escuelas inscriben equipos de pádel → la clasificación del ayuntamiento los muestra', async () => {
    const eq = (await rpc(U.admN, `insert into equipo(organizacion_id,nombre,deporte) values ('${ORG.N}','Norte Pádel','PADEL') returning id`)).rows[0].id;
    await rpc(U.admN, `select inscribir_equipo('${liga}','${eq}')`);
    const eq2 = (await rpc(U.admS, `insert into equipo(organizacion_id,nombre,deporte) values ('${ORG.S}','Sur Pádel','PADEL') returning id`)).rows[0].id;
    await rpc(U.admS, `select inscribir_equipo('${liga}','${eq2}')`);
    assert.equal(await n(U.ayto, `select 1 from v_clasificacion_competicion where competicion_id='${liga}'`), 2);
  });
  test('genera el calendario (1 encuentro) y la liga pasa a en_curso', async () => {
    const r = await rpc(U.ayto, `select generar_calendario('${liga}') c`);
    assert.equal(r.rows[0].c, 1);
    assert.equal((await rows(U.ayto, `select estado from v_ligas where id='${liga}'`))[0].estado, 'en_curso');
  });
  test('PRIVACIDAD: el ayuntamiento no ve las fichas ni plantillas de las escuelas', async () => {
    assert.equal(await n(U.ayto, 'select 1 from jugador'), 0);
    assert.equal(await n(U.ayto, 'select 1 from v_jugadores_equipo'), 0);
  });
  test('un administrador de escuela no puede inscribir equipos de otra escuela', async () => {
    await falla(U.admN, `select inscribir_equipo('${liga}','${EQ['Sur Águilas']}')`, /sin permiso|deporte|abierta/);
  });
});

// ═══════════════════════════ ROL: ADMIN_ESCUELAS ═══════════════════════════
describe('ADMINISTRADOR DE ESCUELA', () => {
  test('pertenencia ADMIN_ESCUELAS de tipo ESCUELA', async () => {
    assert.deepEqual(await rows(U.admN, 'select rol, org_tipo from v_mis_pertenencias'), [{ rol: 'ADMIN_ESCUELAS', org_tipo: 'ESCUELA' }]);
  });
  test('ve solo su organización: 8 jugadores, sus equipos, nada de las otras', async () => {
    assert.equal(await n(U.admN, 'select 1 from organizacion'), 1);
    assert.equal(await n(U.admN, 'select 1 from jugador'), 8);
    assert.equal(await n(U.admN, 'select 1 from equipo'), 3); // 2 del seed + «Norte Pádel» del bloque AYUNTAMIENTO
    assert.equal(await n(U.admN, `select 1 from jugador where organizacion_id='${ORG.S}'`), 0);
  });
  test('CRUD de personas: crea, edita y borra un jugador y lo asigna a un equipo', async () => {
    const id = (await rpc(U.admN, `insert into jugador(organizacion_id,nombre,apellidos,fecha_nacimiento) values ('${ORG.N}','Test','Persona','2015-05-05') returning id`)).rows[0].id;
    await rpc(U.admN, `update jugador set nivel='Medio' where id='${id}'`);
    assert.equal((await rows(U.admN, `select nivel from jugador where id='${id}'`))[0].nivel, 'Medio');
    await rpc(U.admN, `insert into equipo_miembro(equipo_id,jugador_id) values ('${EQ['Norte Rojo']}','${id}')`);
    await rpc(U.admN, `delete from equipo_miembro where jugador_id='${id}'`);
    await rpc(U.admN, `delete from jugador where id='${id}'`);
    assert.equal(await n(U.admN, `select 1 from jugador where id='${id}'`), 0);
  });
  test('no puede meter un jugador de otra organización en su equipo', async () => {
    const j = (await su(`select id from jugador where organizacion_id='${ORG.S}' limit 1`))[0].id;
    await falla(U.admN, `insert into equipo_miembro(equipo_id,jugador_id) values ('${EQ['Norte Rojo']}','${j}')`, /row-level|pertenece/);
  });
  test('invita a un entrenador, a un tutor y a un jugador (con ficha); no en otra organización', async () => {
    const j = (await su(`select id from jugador where organizacion_id='${ORG.N}' limit 1`))[0].id;
    await rpc(U.admN, `select invitar_usuario('${ORG.N}','nuevo.entrenador@x.es','ENTRENADOR')`);
    await rpc(U.admN, `select invitar_usuario('${ORG.N}','nuevo.tutor@x.es','TUTOR','${j}')`);
    await rpc(U.admN, `select invitar_usuario('${ORG.N}','nuevo.jugador@x.es','JUGADOR','${j}')`);
    await falla(U.admN, `select invitar_usuario('${ORG.S}','x@x.es','ENTRENADOR')`, /sin permiso/);
    assert.equal(await n(U.admN, 'select 1 from invitacion'), 3);
  });
  test('ve los usuarios de su organización (admin, organizador, entrenador, tutor)', async () => {
    const r = await rows(U.admN, 'select distinct rol from v_usuarios_org');
    for (const x of ['ADMIN_ESCUELAS', 'ORGANIZADOR_LIGAS', 'ENTRENADOR', 'TUTOR']) assert.ok(r.some((f) => f.rol === x), x);
  });
  test('NO puede crear organizaciones ni darse el rol ADMINISTRADOR', async () => {
    await falla(U.admN, `insert into organizacion(tipo,nombre) values ('ESCUELA','Otra')`, /row-level security/);
    await falla(U.admN, `select invitar_usuario('${ORG.N}','x@x.es','ADMINISTRADOR')`, /rol no invitable/);
    await falla(U.admN, `insert into asignacion_rol(usuario_id,rol_id,organizacion_id) select '${U.admN}', id, null from rol where codigo='ADMINISTRADOR'`, /row-level security/);
  });
  test('NO puede generar calendario ni registrar resultados de una liga organizada por otra escuela', async () => {
    await falla(U.admS, `select generar_calendario('${LIGA}')`, /sin permiso/);
    await falla(U.admS, `select registrar_resultado('${await encuentroProgramado()}','{}')`, /sin permiso/);
  });
  test('SÍ gestiona la liga que organiza su propia escuela (Norte)', async () => {
    const enc = await encuentroProgramado();
    await rpc(U.admN, `select registrar_resultado('${enc}', $1::jsonb)`, [await resultado(enc)]);
    assert.equal((await su(`select estado from encuentro where id=$1`, [enc]))[0].estado, 'FINALIZADO');
  });
  test('un entrenador de otra organización no puede asignarse a su equipo', async () => {
    await falla(U.admN, `insert into entrenador_equipo(equipo_id,usuario_id) values ('${EQ['Norte Azul']}','${U.entS}')`, /row-level security/);
  });
});

// ═══════════════════════════ ROL: ENTRENADOR ═══════════════════════════
describe('ENTRENADOR', () => {
  test('pertenencia ENTRENADOR; ve sus 2 equipos en la liga', async () => {
    assert.deepEqual(await rows(U.entS, 'select rol from v_mis_pertenencias'), [{ rol: 'ENTRENADOR' }]);
    assert.equal(await n(U.entS, `select 1 from v_mis_equipos where competicion_id='${LIGA}'`), 2);
  });
  test('ve la plantilla de sus equipos (9 jugadores de Sur incl. la alumna) y no la de otros', async () => {
    assert.equal(await n(U.entS, 'select 1 from v_jugadores_equipo'), 9);
    assert.equal(await n(U.entS, `select 1 from v_jugadores_equipo where equipo_id='${EQ['Norte Rojo']}'`), 0);
    assert.equal(await n(U.entS, 'select 1 from jugador'), 9);
  });
  test('ve el calendario y la clasificación de la liga (todas las escuelas)', async () => {
    assert.equal(await n(U.entS, `select 1 from v_encuentros_competicion where competicion_id='${LIGA}'`), 15);
    assert.equal(await n(U.entS, `select 1 from v_clasificacion_competicion where competicion_id='${LIGA}'`), 6);
  });
  test('registra el resultado de un encuentro de su equipo; solo la organización lo corrige', async () => {
    const [enc] = await su(`select en.id from encuentro en join inscripcion il on il.id=en.local_inscripcion_id
       join inscripcion iv on iv.id=en.visitante_inscripcion_id
       where en.estado='PROGRAMADO' and (il.equipo_id in ('${EQ['Sur Águilas']}','${EQ['Sur Halcones']}') or iv.equipo_id in ('${EQ['Sur Águilas']}','${EQ['Sur Halcones']}'))
       order by en.id limit 1`);
    await rpc(U.entS, `select registrar_resultado('${enc.id}', $1::jsonb)`, [await resultado(enc.id)]);
    assert.equal((await su(`select estado from encuentro where id=$1`, [enc.id]))[0].estado, 'FINALIZADO');
    await falla(U.entS, `select registrar_resultado('${enc.id}', $1::jsonb)`, /ya está registrado/, [await resultado(enc.id, [[6, 0], [6, 0]])]);
    // la organización sí puede corregirlo
    await rpc(U.org, `select registrar_resultado('${enc.id}', $1::jsonb)`, [await resultado(enc.id, [[6, 0], [6, 0]])]);
  });
  test('NO puede registrar el resultado de un encuentro donde no juega su equipo', async () => {
    const [enc] = await su(`select en.id from encuentro en join inscripcion il on il.id=en.local_inscripcion_id
       join inscripcion iv on iv.id=en.visitante_inscripcion_id
       where en.estado='PROGRAMADO' and il.equipo_id in (select id from equipo where organizacion_id<>'${ORG.S}')
         and iv.equipo_id in (select id from equipo where organizacion_id<>'${ORG.S}') limit 1`);
    assert.ok(enc, 'debe existir un encuentro sin equipos de Sur');
    await falla(U.entS, `select registrar_resultado('${enc.id}', $1::jsonb)`, /sin permiso/, [await resultado(enc.id)]);
  });
  test('no puede alinear a jugadores que no son del equipo', async () => {
    const [enc] = await su(`select en.id from encuentro en join inscripcion il on il.id=en.local_inscripcion_id
       join inscripcion iv on iv.id=en.visitante_inscripcion_id
       where en.estado='PROGRAMADO' and (il.equipo_id in ('${EQ['Sur Águilas']}','${EQ['Sur Halcones']}') or iv.equipo_id in ('${EQ['Sur Águilas']}','${EQ['Sur Halcones']}')) limit 1`);
    assert.ok(enc, 'debe quedar un encuentro programado de Sur');
    const ajeno = (await su(`select jugador_id from equipo_miembro where equipo_id='${EQ['Norte Rojo']}' limit 1`))[0].jugador_id;
    // el lado propio lleva un jugador ajeno al equipo y el rival una plantilla válida (el resto del resultado es correcto)
    const [eq] = await su(`select il.equipo_id l, iv.equipo_id v from encuentro en join inscripcion il on il.id=en.local_inscripcion_id join inscripcion iv on iv.id=en.visitante_inscripcion_id where en.id=$1`, [enc.id]);
    const sur = [EQ['Sur Águilas'], EQ['Sur Halcones']];
    const localEsSur = sur.includes(eq.l);
    const rival = (await su(`select jugador_id from equipo_miembro where equipo_id=$1 limit 1`, [localEsSur ? eq.v : eq.l]))[0].jugador_id;
    const body = JSON.stringify({ partidos: [{ orden: 1, local: [localEsSur ? ajeno : rival], visitante: [localEsSur ? rival : ajeno], sets: [[6, 1], [6, 1]] }] });
    await falla(U.entS, `select registrar_resultado('${enc.id}', $1::jsonb)`, /no pertenece al equipo/, [body]);
  });
  test('NO puede crear equipos, jugadores, invitar, ni generar calendario', async () => {
    await falla(U.entS, `insert into equipo(organizacion_id,nombre,deporte) values ('${ORG.S}','X','TENIS')`, /row-level security/);
    await falla(U.entS, `insert into jugador(organizacion_id,nombre) values ('${ORG.S}','X')`, /row-level security/);
    await falla(U.entS, `select invitar_usuario('${ORG.S}','x@x.es','ENTRENADOR')`, /sin permiso/);
    await falla(U.entS, `select generar_calendario('${LIGA}')`, /sin permiso/);
    await falla(U.entS, `select crear_competicion('${ORG.S}','X','TENIS','ESCUELA')`, /sin permiso/);
  });
  test('NO ve usuarios, invitaciones ni organizaciones ajenas', async () => {
    assert.equal(await n(U.entS, 'select 1 from v_usuarios_org'), 0);
    assert.equal(await n(U.entS, 'select 1 from invitacion'), 0);
    assert.equal(await n(U.entS, 'select 1 from organizacion'), 1);
    assert.equal(await n(U.entS, 'select 1 from v_organizaciones_admin'), 0);
  });
  test('incomparecencia: la anota el entrenador y puntúa victoria para el rival', async () => {
    const [enc] = await su(`select en.id, (il.equipo_id='${EQ['Este Pioneros']}') es_local from encuentro en join inscripcion il on il.id=en.local_inscripcion_id
       join inscripcion iv on iv.id=en.visitante_inscripcion_id
       where en.estado='PROGRAMADO' and (il.equipo_id='${EQ['Este Pioneros']}' or iv.equipo_id='${EQ['Este Pioneros']}') limit 1`);
    const falta = enc.es_local ? 'local' : 'visitante';
    await rpc(U.entE, `select registrar_resultado('${enc.id}', $1::jsonb)`, [JSON.stringify({ incomparecencia: falta })]);
    const e = (await su(`select estado, puntos_local, puntos_visitante from encuentro where id=$1`, [enc.id]))[0];
    assert.equal(e.estado, 'NO_PRESENTADO');
    assert.equal(enc.es_local ? e.puntos_local : e.puntos_visitante, 0);
    assert.equal(enc.es_local ? e.puntos_visitante : e.puntos_local, 3);
  });
});

// ═══════════════════════════ ROL: TUTOR ═══════════════════════════
describe('TUTOR', () => {
  test('pertenencia TUTOR; una ficha (la de su tutelado) y ningún jugador más', async () => {
    assert.deepEqual(await rows(U.tutor, 'select rol from v_mis_pertenencias'), [{ rol: 'TUTOR' }]);
    const f = await rows(U.tutor, 'select relacion, nombre from v_mis_fichas');
    assert.equal(f.length, 1);
    assert.equal(f[0].relacion, 'tutor');
    assert.equal(await n(U.tutor, 'select 1 from jugador'), 1);
  });
  test('ve el equipo de su tutelado y la clasificación de la liga', async () => {
    const eq = await rows(U.tutor, `select equipo, rol from v_mis_equipos where competicion_id='${LIGA}'`);
    assert.deepEqual(eq, [{ equipo: 'Norte Rojo', rol: 'tutor' }]);
    assert.equal(await n(U.tutor, `select 1 from v_clasificacion_competicion where competicion_id='${LIGA}'`), 6);
  });
  test('NO puede modificar la ficha, ni invitar, ni inscribir, ni registrar resultados', async () => {
    const j = (await rows(U.tutor, 'select jugador_id from v_mis_fichas'))[0].jugador_id;
    assert.equal((await rpc(U.tutor, `update jugador set nombre='Hack' where id='${j}' returning id`)).rows.length, 0);
    await falla(U.tutor, `select invitar_usuario('${ORG.N}','x@x.es','TUTOR')`, /sin permiso/);
    await falla(U.tutor, `select inscribir_equipo('${LIGA}','${EQ['Norte Rojo']}')`, /sin permiso/);
    await falla(U.tutor, `select registrar_resultado('${await encuentroProgramado()}','{}')`, /sin permiso/);
    assert.notEqual((await su(`select nombre from jugador where id='${j}'`))[0].nombre, 'Hack');
  });
  test('PRIVACIDAD: nombre completo del tutelado, «Nombre I.» para el resto', async () => {
    const r = await rows(U.tutor, `select nombre_mostrado from v_jugadores_competicion where competicion_id='${LIGA}'`);
    assert.ok(r.length > 0);
    assert.ok(r.some((x) => /\s\p{Lu}\.$/u.test(x.nombre_mostrado)), 'algún nombre abreviado');
  });
});

// ═══════════════════════════ ROL: JUGADOR (alumno) ═══════════════════════════
describe('JUGADOR', () => {
  test('pertenencia JUGADOR; su ficha es propia', async () => {
    assert.deepEqual(await rows(U.alumno, 'select rol from v_mis_pertenencias'), [{ rol: 'JUGADOR' }]);
    const f = await rows(U.alumno, 'select relacion, nombre, mano_dominante from v_mis_fichas');
    assert.deepEqual(f, [{ relacion: 'propia', nombre: 'Alma', mano_dominante: 'ZURDO' }]);
  });
  test('ve su equipo (Sur Águilas) como alumno y la clasificación de la liga', async () => {
    assert.deepEqual(await rows(U.alumno, `select equipo, rol from v_mis_equipos where competicion_id='${LIGA}'`), [{ equipo: 'Sur Águilas', rol: 'alumno' }]);
    assert.equal(await n(U.alumno, `select 1 from v_clasificacion_competicion where competicion_id='${LIGA}'`), 6);
  });
  test('NO ve fichas ajenas ni siquiera de su propio equipo', async () => {
    assert.equal(await n(U.alumno, 'select 1 from jugador'), 1);
  });
  test('NO puede escribir nada: ni fichas, ni resultados, ni invitar, ni crear ligas', async () => {
    await falla(U.alumno, `insert into jugador(organizacion_id,nombre) values ('${ORG.S}','X')`, /row-level security/);
    await falla(U.alumno, `select registrar_resultado('${await encuentroProgramado()}','{}')`, /sin permiso/);
    await falla(U.alumno, `select invitar_usuario('${ORG.S}','x@x.es','JUGADOR')`, /sin permiso/);
    await falla(U.alumno, `select crear_competicion('${ORG.S}','X','TENIS','ESCUELA')`, /sin permiso/);
    await falla(U.alumno, `select generar_calendario('${LIGA}')`, /sin permiso/);
    assert.equal((await rpc(U.alumno, `update jugador set nivel='Pro' returning id`)).rows.length, 0);
  });
  test('ve las plantillas de toda su escuela (observación de privacidad) pero no usuarios', async () => {
    // OBSERVACIÓN: v_jugadores_equipo usa es_miembro(org): un jugador ve nombre y apellidos de los 9 jugadores de Sur
    assert.equal(await n(U.alumno, 'select 1 from v_jugadores_equipo'), 9);
    assert.equal(await n(U.alumno, 'select 1 from v_usuarios_org'), 0);
  });
});

// ═══════════════════════════ TRANSVERSAL ═══════════════════════════
describe('TRANSVERSAL / seguridad', () => {
  test('todas las tablas de public tienen RLS activada', async () => {
    const r = await su(`select relname from pg_class c join pg_namespace n on n.oid=c.relnamespace
       where n.nspname='public' and c.relkind='r' and not c.relrowsecurity`);
    assert.deepEqual(r, []);
  });
  test('usuario sin ningún rol: no ve nada y no puede escribir', async () => {
    const x = '10000000-0000-0000-0000-0000000000ff';
    await db.exec(`insert into auth.users(id,email) values ('${x}','sinrol@x.es')`);
    for (const t of ['organizacion', 'jugador', 'equipo', 'competicion', 'v_ligas', 'v_mis_equipos', 'v_mis_fichas', 'v_mis_pertenencias', 'invitacion', 'asignacion_rol'])
      assert.equal(await n(x, `select 1 from ${t}`), 0, t);
    await falla(x, `select crear_competicion('${ORG.N}','X','TENIS','ESCUELA')`, /sin permiso/);
  });
  test('ANÓNIMO (con los permisos por defecto de Supabase) no lee ni ejecuta nada útil', async () => {
    await db.exec(`grant usage on schema public, auth to anon; grant select on all tables in schema public to anon;
                   grant execute on all functions in schema public to anon; grant execute on function auth.uid() to anon`);
    await db.exec('reset role; set role anon');
    try {
      for (const t of ['organizacion', 'jugador', 'competicion', 'v_ligas', 'v_ligas_abiertas', 'v_encuentros_competicion',
        'v_clasificacion_competicion', 'v_jugadores_competicion', 'v_mis_fichas', 'v_usuarios_org', 'v_organizaciones_admin'])
        // seguro si no devuelve filas o si Postgres deniega el acceso (las vistas llaman a funciones app.* que anon no puede ejecutar)
        assert.equal(await db.query(`select 1 from ${t}`).then((r) => r.rows.length, (e) => (/permission denied/.test(e.message) ? 0 : Promise.reject(e))), 0, `anon ve ${t}`);
      await assert.rejects(() => db.query(`select crear_competicion('${ORG.N}','X','TENIS','ESCUELA')`), /sin permiso/);
      await assert.rejects(() => db.query(`select invitar_usuario('${ORG.N}','x@x.es','ENTRENADOR')`), /sin permiso/);
      await assert.rejects(() => db.query(`select generar_calendario('${LIGA}')`), /sin permiso/);
    } finally { await db.exec('reset role'); }
  });
  test('un usuario no puede auto-asignarse roles ni crear invitaciones', async () => {
    await falla(U.alumno, `insert into asignacion_rol(usuario_id,rol_id,organizacion_id) select '${U.alumno}', id, '${ORG.S}' from rol where codigo='ADMIN_ESCUELAS'`, /row-level security/);
    await falla(U.alumno, `insert into invitacion(organizacion_id,email,rol_id) select '${ORG.S}','x@x.es', id from rol where codigo='ADMIN_ESCUELAS'`, /row-level security/);
  });
  test('cada usuario solo ve su perfil en la tabla usuario (salvo el admin de su organización)', async () => {
    assert.equal(await n(U.alumno, 'select 1 from usuario'), 1);
    assert.equal(await n(U.entS, 'select 1 from usuario'), 1);
    assert.ok((await n(U.admS, 'select 1 from usuario')) > 1);
  });
  test('aislamiento entre escuelas: Sur no ve nada de Este', async () => {
    for (const [t, col] of [['jugador', 'organizacion_id'], ['equipo', 'organizacion_id'], ['organizacion', 'id']])
      assert.equal(await n(U.admS, `select 1 from ${t} where ${col}='${ORG.E}'`), 0, t);
    assert.equal(await n(U.admS, `select 1 from v_usuarios_org where organizacion_id='${ORG.E}'`), 0);
  });
});

// ═══════════════════════════ REGRESIÓN 0003 (endurecer permisos) ═══════════════════════════
describe('REGRESIÓN 0003', () => {
  test('el usuario edita su nombre/teléfono pero no su correo', async () => {
    await rpc(U.alumno, `update usuario set nombre='Alma B', telefono='600000000' where id='${U.alumno}'`);
    assert.equal((await rows(U.alumno, 'select nombre from usuario'))[0].nombre, 'Alma B');
    await falla(U.alumno, `update usuario set email='otro@x.es' where id='${U.alumno}'`, /permission denied/);
  });
  test('una invitación no puede capturarse cambiando el correo propio', async () => {
    await falla(U.entS, `update usuario set email='capturar@x.es' where id='${U.entS}'`, /permission denied/);
    await rpc(U.admS, `select invitar_usuario('${ORG.S}','capturar@x.es','ENTRENADOR')`);
    assert.equal((await su(`select 1 from asignacion_rol ar join usuario u on u.id=ar.usuario_id where u.email='capturar@x.es'`)).length, 0);
  });
  test('las inscripciones solo se crean por inscribir_equipo, no por inserción directa', async () => {
    const liga = (await rpc(U.org, `select crear_competicion('${ORG.N}','Privada 0003','TENIS','ESCUELA') id`)).rows[0].id;
    const cat = (await su('select id from categoria where competicion_id=$1', [liga]))[0].id;
    await falla(U.org, `insert into inscripcion(categoria_id, equipo_id, estado) values ($1, $2, 'ACEPTADA')`, /row-level security/, [cat, EQ['Sur Águilas']]);
    await su(`update competicion set estado='INSCRIPCION_ABIERTA' where id=$1`, [liga]);
    await falla(U.org, `select inscribir_equipo($1,$2)`, /sin permiso|privada/, [liga, EQ['Sur Águilas']]); // y por la RPC tampoco
    await rpc(U.admN, `select inscribir_equipo($1,$2)`, [liga, EQ['Norte Rojo']]); // el flujo legítimo sigue funcionando
  });
});

// ═══════════════════════════ REGRESIÓN 0004 (robustez de datos) ═══════════════════════════
describe('REGRESIÓN 0004', () => {
  test('el entrenador registra solo con los jugadores de SU lado (no puede leer la plantilla rival)', async () => {
    const [enc] = await su(`select en.id, il.equipo_id l, iv.equipo_id v from encuentro en join inscripcion il on il.id=en.local_inscripcion_id
       join inscripcion iv on iv.id=en.visitante_inscripcion_id join jornada j on j.id=en.jornada_id join categoria ca on ca.id=j.categoria_id
       where ca.competicion_id=$1 and en.estado='PROGRAMADO' and (il.equipo_id=$2 or iv.equipo_id=$2) limit 1`, [LIGA, EQ['Este Cometas']]);
    const propios = (await su(`select jugador_id from equipo_miembro where equipo_id=$1 order by jugador_id`, [EQ['Este Cometas']])).map((r) => r.jugador_id);
    const lado = enc.l === EQ['Este Cometas'] ? 'local' : 'visitante';
    const body = JSON.stringify({ partidos: [{ orden: 1, [lado]: [propios[0]], sets: [[6, 2], [6, 3]] }] });
    await rpc(U.entE, `select registrar_resultado('${enc.id}', $1::jsonb)`, [body]);
    assert.equal((await su(`select estado from encuentro where id=$1`, [enc.id]))[0].estado, 'FINALIZADO');
  });
  test('un partido con sets pero sin ningún jugador se rechaza', async () => {
    const [enc] = await su(`select en.id, il.equipo_id l from encuentro en join inscripcion il on il.id=en.local_inscripcion_id
       join jornada j on j.id=en.jornada_id join categoria ca on ca.id=j.categoria_id where ca.competicion_id=$1 and en.estado='PROGRAMADO' limit 1`, [LIGA]);
    const dueno = (await su(`select usuario_id from entrenador_equipo where equipo_id=$1`, [enc.l]))[0].usuario_id;
    await falla(dueno, `select registrar_resultado('${enc.id}', $1::jsonb)`, /faltan los jugadores/, [JSON.stringify({ partidos: [{ orden: 1, sets: [[6, 0], [6, 0]] }] })]);
  });
  test('marcadores: 30-0 y super tie-break 10-8 valen; 31-0, 99-0 y más de 5 sets no', async () => {
    const [enc] = await su(`select en.id, il.equipo_id l from encuentro en join inscripcion il on il.id=en.local_inscripcion_id
       join jornada j on j.id=en.jornada_id join categoria ca on ca.id=j.categoria_id where ca.competicion_id=$1 and en.estado='PROGRAMADO' limit 1`, [LIGA]);
    const dueno = (await su(`select usuario_id from entrenador_equipo where equipo_id=$1`, [enc.l]))[0].usuario_id;
    const j = (await su(`select jugador_id from equipo_miembro where equipo_id=$1 limit 1`, [enc.l]))[0].jugador_id;
    const enviar = (sets) => rpc(dueno, `select registrar_resultado('${enc.id}', $1::jsonb)`, [JSON.stringify({ partidos: [{ orden: 1, local: [j], sets }] })]);
    await falla(dueno, `select registrar_resultado('${enc.id}', $1::jsonb)`, /marcador de set no válido/, [JSON.stringify({ partidos: [{ orden: 1, local: [j], sets: [[31, 0]] }] })]);
    await assert.rejects(() => enviar([[99, 0]]), /marcador de set no válido/);
    await assert.rejects(() => enviar([[6, 0], [0, 6], [6, 0], [0, 6], [6, 0], [0, 6]]), /demasiados sets/);
    await enviar([[6, 4], [3, 6], [10, 8]]);
  });
  test('jugador repetido y borrado de un jugador con partidos dan mensajes claros', async () => {
    const [enc] = await su(`select en.id, il.equipo_id l from encuentro en join inscripcion il on il.id=en.local_inscripcion_id
       join jornada j on j.id=en.jornada_id join categoria ca on ca.id=j.categoria_id where ca.competicion_id=$1 and en.estado='PROGRAMADO' limit 1`, [LIGA]);
    const dueno = (await su(`select usuario_id from entrenador_equipo where equipo_id=$1`, [enc.l]))[0].usuario_id;
    const j = (await su(`select jugador_id from equipo_miembro where equipo_id=$1 limit 1`, [enc.l]))[0].jugador_id;
    await falla(dueno, `select registrar_resultado('${enc.id}', $1::jsonb)`, /jugador repetido/, [JSON.stringify({ partidos: [{ orden: 3, local: [j, j], sets: [[6, 0]] }] })]);
    const jugo = (await su(`select pj.jugador_id, j.organizacion_id from partido_jugador pj join jugador j on j.id=pj.jugador_id limit 1`))[0];
    const adm = (await su(`select usuario_id from asignacion_rol ar join rol r on r.id=ar.rol_id where r.codigo='ADMIN_ESCUELAS' and ar.organizacion_id=$1`, [jugo.organizacion_id]))[0].usuario_id;
    await falla(adm, `delete from jugador where id='${jugo.jugador_id}'`, /JUGADOR_CON_PARTIDOS/);
  });
  test('competición: no se cambia organización/organizador; deporte y tipo solo en borrador sin equipos', async () => {
    const c = (await rpc(U.org, `select crear_competicion('${ORG.N}','Borrador 0004','TENIS','ESCUELA') id`)).rows[0].id;
    await rpc(U.org, `update competicion set deporte='PADEL', tipo='ENTRE_ESCUELAS', nombre='Renombrada' where id='${c}'`); // borrador sin equipos: libre
    await falla(U.org, `update competicion set organizacion_id='${ORG.S}' where id='${c}'`, /no se puede cambiar la organización/);
    await falla(U.org, `update competicion set organizador_id='${U.admN}' where id='${c}'`, /no se puede cambiar la organización/);
    await rpc(U.org, `update competicion set estado='INSCRIPCION_ABIERTA' where id='${c}'`);
    await falla(U.org, `update competicion set deporte='TENIS' where id='${c}'`, /no se pueden cambiar/);
    await rpc(U.super, `update competicion set organizacion_id='${ORG.N}', nombre='Admin puede' where id='${c}'`);
  });
  test('invitar tutor/jugador exige la ficha', async () => {
    await falla(U.admN, `select invitar_usuario('${ORG.N}','sin.ficha@x.es','TUTOR')`, /falta la ficha/);
    await falla(U.admN, `select invitar_usuario('${ORG.N}','sin.ficha@x.es','JUGADOR')`, /falta la ficha/);
  });
  test('las invitaciones caducan a los 30 días y «perfil» no distingue mayúsculas', async () => {
    await rpc(U.admN, `select invitar_usuario('${ORG.N}','caduca@x.es','ENTRENADOR')`);
    const [inv] = await su(`select caduca_en > now() + interval '29 days' as ok from invitacion where email='caduca@x.es'`);
    assert.equal(inv.ok, true);
    await db.exec(`set app.alta_libre = ''`);
    try {
      await su(`update invitacion set caduca_en = now() - interval '1 day' where email='caduca@x.es'`);
      await assert.rejects(() => db.query(`insert into auth.users(id,email) values ('10000000-0000-0000-0000-0000000000c1','caduca@x.es')`), /REGISTRO_SOLO_INVITACION/);
      await db.query(`insert into auth.users(id,email,raw_user_meta_data) values ('10000000-0000-0000-0000-0000000000c2','mayus@x.es','{"perfil":"Escuela","entidad":"Escuela Mayúsculas"}')`);
      assert.equal((await su(`select 1 from organizacion where nombre='Escuela Mayúsculas'`)).length, 1);
    } finally { await db.exec(`set app.alta_libre = 'on'`); }
  });
});
