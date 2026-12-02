// Ligaria FRIENDS: organizador independiente de un GRUPO_AMIGOS (alta web perfil «organizador»).
// Exploratorio: cada test afirma el comportamiento deseable del producto; los que fallan son hallazgos.
import { test, before, describe } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import { nuevaBD, como } from './harness.js';

const seed = readFileSync(path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'seed.sql'), 'utf8');
const id = (n) => `20000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const SU = '10000000-0000-0000-0000-000000000001'; // superadmin del seed
const ADM_N = '10000000-0000-0000-0000-000000000003'; // admin escuela Norte
const OLGA = id(1), PEDRO = id(2);
let db, OG, OP;
const rows = (uid, sql, p) => como(db, uid, async (q) => (await q(sql, p)).rows);
const rpc = (uid, sql, p) => como(db, uid, (q) => q(sql, p));
const su = async (sql, p) => (await db.query(sql, p)).rows;

before(async () => {
  db = await nuevaBD();
  await db.exec(seed);
  await db.exec(`set app.alta_libre = 'off'`);
  await db.exec(`insert into auth.users(id,email,raw_user_meta_data) values
    ('${OLGA}','olga@x.es','{"nombre":"Olga","perfil":"organizador","entidad":"Pádel del jueves"}'),
    ('${PEDRO}','pedro@x.es','{"nombre":"Pedro","perfil":"organizador"}')`);
  await db.exec(`set app.alta_libre = 'on'`);
  OG = (await su(`select id from organizacion where nombre='Pádel del jueves'`))[0].id;
  OP = (await su(`select id from organizacion where nombre='Ligas de Pedro'`))[0].id;
});

describe('FRIENDS · alta y rol', () => {
  test('el alta crea un GRUPO_AMIGOS con rol ORGANIZADOR_LIGAS', async () => {
    assert.deepEqual(await rows(OLGA, 'select org_tipo, rol, organizacion from v_mis_pertenencias'),
      [{ org_tipo: 'GRUPO_AMIGOS', rol: 'ORGANIZADOR_LIGAS', organizacion: 'Pádel del jueves' }]);
  });
  test('crea una liga entre amigos', async () => {
    await rpc(OLGA, `select crear_competicion('${OG}','Liga jueves','PADEL','AMIGOS')`);
    assert.equal((await rows(OLGA, 'select 1 from v_ligas')).length, 1);
  });
  test('F1 · un grupo de amigos solo debería poder crear ligas de tipo AMIGOS (no MUNICIPAL ni ENTRE_ESCUELAS)', async () => {
    for (const t of ['MUNICIPAL', 'ENTRE_ESCUELAS']) {
      await assert.rejects(() => rpc(OLGA, `select crear_competicion('${OG}','Falsa ${t}','PADEL','${t}')`), undefined,
        `un GRUPO_AMIGOS ha creado una liga ${t} (se mostraría a todas las escuelas)`);
    }
  });
  test('F2 · una escuela/ayuntamiento no debería crear ligas AMIGOS ni de otro tipo que el suyo', async () => {
    await assert.rejects(() => rpc(ADM_N, `select crear_competicion((select id from organizacion where nombre='Club de Tenis Norte'),'X','TENIS','MUNICIPAL')`), undefined,
      'una ESCUELA ha creado una liga MUNICIPAL');
  });
});

describe('FRIENDS · ¿puede montar su liga de principio a fin?', () => {
  test('F3 · el organizador puede crear equipos y jugadores de su grupo', async () => {
    await rpc(OLGA, `insert into equipo(organizacion_id,nombre,tipo,deporte) values ('${OG}','Los Pistoleros','PAREJA','PADEL')`);
    await rpc(OLGA, `insert into jugador(organizacion_id,nombre,apellidos) values ('${OG}','Ana','García')`);
  });
  test('F4 · el organizador puede invitar a amigos (jugadores) a su grupo', async () => {
    await rpc(OLGA, `select invitar_usuario('${OG}','amigo@x.es','JUGADOR', null)`);
  });
});

describe('FRIENDS · flujo completo montado por el superadmin (equipos/jugadores creados por soporte)', () => {
  let LIGA, E1, E2, J = [];
  before(async () => {
    LIGA = (await rows(OLGA, `select id from competicion where organizacion_id='${OG}' order by created_at limit 1`))[0]?.id;
    if (!LIGA) LIGA = (await rpc(OLGA, `select crear_competicion('${OG}','Liga jueves','PADEL','AMIGOS') id`)).rows[0].id;
    E1 = (await su(`insert into equipo(organizacion_id,nombre,tipo,deporte) values ('${OG}','Pistoleros','PAREJA','PADEL') returning id`))[0].id;
    E2 = (await su(`insert into equipo(organizacion_id,nombre,tipo,deporte) values ('${OG}','Cañoneros','PAREJA','PADEL') returning id`))[0].id;
    for (const [e, ns] of [[E1, ['Ana', 'Beto']], [E2, ['Carla', 'Dani']]]) {
      for (const nom of ns) {
        const j = (await su(`insert into jugador(organizacion_id,nombre,apellidos) values ('${OG}','${nom}','X') returning id`))[0].id;
        await su(`insert into equipo_miembro(equipo_id,jugador_id) values ('${e}','${j}')`);
        J.push(j);
      }
    }
  });
  test('abre inscripción, inscribe a los dos equipos, genera el calendario', async () => {
    await rpc(OLGA, `update competicion set estado='INSCRIPCION_ABIERTA' where id='${LIGA}'`);
    await rpc(OLGA, `select inscribir_equipo('${LIGA}','${E1}')`);
    await rpc(OLGA, `select inscribir_equipo('${LIGA}','${E2}')`);
    const r = await rpc(OLGA, `select generar_calendario('${LIGA}') n`);
    assert.equal(Number(r.rows[0].n), 1);
  });
  test('registra un resultado como organizador y la clasificación lo refleja', async () => {
    const e =(await su(`select en.id, il.equipo_id l, iv.equipo_id v from encuentro en join inscripcion il on il.id=en.local_inscripcion_id
       join inscripcion iv on iv.id=en.visitante_inscripcion_id join categoria ca on ca.id=il.categoria_id where ca.competicion_id='${LIGA}'`))[0];
    const roster = async (eq) => (await su(`select jugador_id from equipo_miembro where equipo_id='${eq}' order by jugador_id`)).map((r) => r.jugador_id);
    const l = await roster(e.l), v = await roster(e.v);
    // formato fijo de la app: 2 individuales + 1 dobles
    const S = [[6, 3], [6, 4]];
    const body = JSON.stringify({ partidos: [
      { orden: 1, local: [l[0]], visitante: [v[0]], sets: S },
      { orden: 2, local: [l[1]], visitante: [v[1]], sets: S },
      { orden: 3, local: l, visitante: v, sets: S }] });
    await rpc(OLGA, `select registrar_resultado('${e.id}', $1::jsonb)`, [body]);
    const c = await rows(OLGA, `select puntos from v_clasificacion_competicion where competicion_id='${LIGA}' order by posicion`);
    assert.deepEqual(c.map((x) => Number(x.puntos)), [3, 0]);
  });
  test('AISLAMIENTO: otro grupo de amigos y las escuelas no ven nada de este grupo', async () => {
    assert.equal((await rows(PEDRO, 'select 1 from competicion')).length, 0);
    assert.equal((await rows(PEDRO, 'select 1 from equipo')).length, 0);
    assert.equal((await rows(PEDRO, 'select 1 from jugador')).length, 0);
    assert.equal((await rows(ADM_N, `select 1 from competicion where organizacion_id='${OG}'`)).length, 0);
    assert.equal((await rows(ADM_N, `select 1 from jugador where organizacion_id='${OG}'`)).length, 0);
  });
  test('AISLAMIENTO: el organizador de amigos no ve las escuelas ni sus ligas', async () => {
    assert.equal((await rows(PEDRO, 'select 1 from organizacion')).length, 1);
    assert.equal((await rows(OLGA, `select 1 from competicion where organizacion_id <> '${OG}'`)).length, 0);
    assert.equal((await rows(OLGA, `select 1 from jugador where organizacion_id <> '${OG}'`)).length, 0);
  });
  test('un organizador de amigos no puede gestionar la liga de otro grupo', async () => {
    await assert.rejects(() => rpc(PEDRO, `select generar_calendario('${LIGA}')`), /sin permiso/);
    await assert.rejects(() => rpc(PEDRO, `select inscribir_equipo('${LIGA}','${E1}')`), /sin permiso/);
  });
});
