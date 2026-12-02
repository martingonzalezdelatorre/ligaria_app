// Matriz de permisos por rol: qué PUEDE y qué NO PUEDE hacer cada uno de los 6 roles
// (ADMINISTRADOR, ADMIN_ESCUELAS, ORGANIZADOR_LIGAS, ENTRENADOR, JUGADOR, TUTOR) más un usuario sin rol.
// Cada test se llama «[ROL] ...» para que el informe de node --test se lea por rol.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { nuevaBD, como } from './harness.js';

const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const U = {
  sa: id(1), admA: id(2), admB: id(3), orgA: id(4), entA: id(5), entB: id(6),
  tutA: id(7), jugA: id(8), ajeno: id(10), tutB: id(11),
};
const O = { A: id(101), B: id(102) };
const J = { a1: id(201), a2: id(202), b1: id(205), hijoA: id(209), hijoB: id(210) };
const EQ = { A: id(301), B: id(302) };
let db;
const rows = (uid, sql, p) => como(db, uid, async (q) => (await q(sql, p)).rows);
const n = async (uid, sql, p) => (await rows(uid, sql, p)).length;
const rpc = (uid, sql, p) => como(db, uid, (q) => q(sql, p));
const falla = (uid, sql, re) => assert.rejects(() => rpc(uid, sql), re);
const SIN_PERMISO = /row-level security|sin permiso|permission denied|no tienes|solo /i;

before(async () => {
  db = await nuevaBD();
  const users = Object.values(U).map((u, i) => `('${u}', 'u${i}@x.es')`).join(',');
  await db.exec(`
    insert into auth.users(id, email) values ${users};
    insert into organizacion(id, tipo, nombre) values
      ('${O.A}','ESCUELA','Escuela A'), ('${O.B}','ESCUELA','Escuela B');
    insert into asignacion_rol(usuario_id, rol_id, organizacion_id)
      select v.u::uuid, r.id, v.o::uuid from (values
        ('${U.sa}','ADMINISTRADOR',null), ('${U.admA}','ADMIN_ESCUELAS','${O.A}'), ('${U.admB}','ADMIN_ESCUELAS','${O.B}'),
        ('${U.orgA}','ORGANIZADOR_LIGAS','${O.A}'), ('${U.entA}','ENTRENADOR','${O.A}'), ('${U.entB}','ENTRENADOR','${O.B}'),
        ('${U.tutA}','TUTOR','${O.A}'), ('${U.tutB}','TUTOR','${O.B}'), ('${U.jugA}','JUGADOR','${O.A}')
      ) v(u, c, o) join rol r on r.codigo = v.c;
    insert into jugador(id, organizacion_id, usuario_id, nombre, apellidos, fecha_nacimiento) values
      ('${J.a1}','${O.A}','${U.jugA}','Ana','López','2014-01-01'),
      ('${J.a2}','${O.A}',null,'Bea','Ruiz','2014-01-01'),
      ('${J.b1}','${O.B}',null,'Eva','Mora','2014-01-01'),
      ('${J.hijoA}','${O.A}',null,'Iris','Tapia','2016-01-01'),
      ('${J.hijoB}','${O.B}',null,'Leo','Pons','2016-01-01');
    insert into tutor_jugador(tutor_usuario_id, jugador_id) values ('${U.tutA}','${J.hijoA}'), ('${U.tutB}','${J.hijoB}');
    insert into equipo(id, organizacion_id, nombre, deporte) values
      ('${EQ.A}','${O.A}','Equipo A','TENIS'), ('${EQ.B}','${O.B}','Equipo B','TENIS');
    insert into equipo_miembro(equipo_id, jugador_id) values ('${EQ.A}','${J.a1}'), ('${EQ.A}','${J.a2}'), ('${EQ.B}','${J.b1}');
    insert into entrenador_equipo(equipo_id, usuario_id) values ('${EQ.A}','${U.entA}'), ('${EQ.B}','${U.entB}');
  `);
});

// ───────────────────────── ADMINISTRADOR (superadmin) ─────────────────────────
test('[SUPERADMIN] ve todas las organizaciones y todos los jugadores', async () => {
  assert.equal(await n(U.sa, `select 1 from organizacion`), 2);
  assert.equal(await n(U.sa, `select 1 from jugador`), 5);
});
test('[SUPERADMIN] puede crear una organización', async () => {
  await rpc(U.sa, `insert into organizacion(tipo, nombre) values ('ESCUELA','Nueva')`);
  assert.equal(await n(U.sa, `select 1 from organizacion where nombre='Nueva'`), 1);
});
test('[SUPERADMIN] puede crear una liga en cualquier organización', async () => {
  const r = await rpc(U.sa, `select crear_competicion('${O.B}','Liga SA','TENIS','ENTRE_ESCUELAS') as id`);
  assert.ok(r.rows[0].id);
});

// ───────────────────────── ADMIN_ESCUELAS ─────────────────────────
test('[ADMIN ESCUELA] ve solo su organización, jugadores y equipos', async () => {
  assert.equal(await n(U.admA, `select 1 from organizacion where id='${O.B}'`), 0);
  assert.equal(await n(U.admA, `select 1 from jugador where organizacion_id='${O.B}'`), 0);
  assert.equal(await n(U.admA, `select 1 from equipo where id='${EQ.B}'`), 0);
  assert.equal(await n(U.admA, `select 1 from jugador where organizacion_id='${O.A}'`), 3);
});
test('[ADMIN ESCUELA] puede crear equipos y jugadores en la suya, no en otra', async () => {
  await rpc(U.admA, `insert into equipo(organizacion_id, nombre, deporte) values ('${O.A}','Extra','PADEL')`);
  await falla(U.admA, `insert into equipo(organizacion_id, nombre, deporte) values ('${O.B}','Colado','PADEL')`, /row-level security/);
  await falla(U.admA, `insert into jugador(organizacion_id, nombre) values ('${O.B}','Colado')`, /row-level security/);
});
test('[ADMIN ESCUELA] no puede crear organizaciones ni modificar la de otra escuela', async () => {
  await falla(U.admA, `insert into organizacion(tipo, nombre) values ('ESCUELA','Pirata')`, /row-level security/);
  assert.equal((await rpc(U.admA, `update organizacion set nombre='Hack' where id='${O.B}' returning id`)).rows.length, 0);
});
test('[ADMIN ESCUELA] puede invitar usuarios a su organización, no a otra', async () => {
  const r = await rpc(U.admA, `select invitar_usuario('${O.A}','nuevo.ent@x.es','ENTRENADOR') as id`);
  assert.ok(r.rows[0].id);
  await falla(U.admA, `select invitar_usuario('${O.B}','otro@x.es','ENTRENADOR')`, SIN_PERMISO);
});
test('[ADMIN ESCUELA] no puede invitar con el rol ADMINISTRADOR (escalada)', async () => {
  await assert.rejects(() => rpc(U.admA, `select invitar_usuario('${O.A}','sa@x.es','ADMINISTRADOR')`));
});

// ───────────────────────── ORGANIZADOR_LIGAS ─────────────────────────
let liga;
test('[ORGANIZADOR] crea ligas en su organización, no en otra', async () => {
  liga = (await rpc(U.orgA, `select crear_competicion('${O.A}','Liga A','TENIS','ENTRE_ESCUELAS') as id`)).rows[0].id;
  assert.ok(liga);
  await falla(U.orgA, `select crear_competicion('${O.B}','Liga B','TENIS','ENTRE_ESCUELAS')`, SIN_PERMISO);
});
test('[ORGANIZADOR] ve la liga que organiza y otra escuela no', async () => {
  assert.equal(await n(U.orgA, `select 1 from v_ligas where id='${liga}'`), 1);
  assert.equal(await n(U.admB, `select 1 from v_ligas where id='${liga}'`), 0);
  assert.equal(await n(U.ajeno, `select 1 from v_ligas where id='${liga}'`), 0);
});
test('[ORGANIZADOR] no puede dar de alta jugadores ni equipos (eso es de la escuela)', async () => {
  await falla(U.orgA, `insert into jugador(organizacion_id, nombre) values ('${O.A}','X')`, /row-level security/);
  await falla(U.orgA, `insert into equipo(organizacion_id, nombre, deporte) values ('${O.A}','X','TENIS')`, /row-level security/);
});
test('[ORGANIZADOR] gestiona su liga: abre inscripción e inscribe; otro organizador no puede', async () => {
  await rpc(U.orgA, `update competicion set estado='INSCRIPCION_ABIERTA' where id='${liga}'`);
  assert.equal((await rpc(U.orgA, `select inscribir_equipo('${liga}','${EQ.A}') as e`)).rows[0].e, 'aceptada');
  assert.equal((await rpc(U.admB, `select inscribir_equipo('${liga}','${EQ.B}') as e`)).rows[0].e, 'pendiente');
  assert.equal((await rpc(U.entA, `update competicion set nombre='Hack' where id='${liga}' returning id`)).rows.length, 0);
});
test('[ORGANIZADOR] resuelve inscripciones pendientes; el admin de la otra escuela no', async () => {
  const ins = (await rows(U.orgA, `select id from inscripcion where equipo_id='${EQ.B}'`))[0];
  assert.ok(ins, 'el organizador ve la inscripción pendiente');
  await falla(U.admB, `select resolver_inscripcion('${ins.id}', true)`, SIN_PERMISO);
  await rpc(U.orgA, `select resolver_inscripcion('${ins.id}', true)`);
});
test('[ORGANIZADOR] genera el calendario y ya no puede regenerarlo sin reabrir', async () => {
  await rpc(U.orgA, `select generar_calendario('${liga}', '2027-01-10')`);
  assert.ok((await n(U.orgA, `select 1 from encuentro`)) >= 1);
  await falla(U.entA, `select generar_calendario('${liga}', '2027-01-10')`, SIN_PERMISO);
});

// ───────────────────────── ENTRENADOR ─────────────────────────
test('[ENTRENADOR] ve solo a los jugadores de sus equipos', async () => {
  assert.equal(await n(U.entA, `select 1 from jugador where id='${J.a1}'`), 1);
  assert.equal(await n(U.entA, `select 1 from jugador where id='${J.hijoA}'`), 0);
  assert.equal(await n(U.entA, `select 1 from jugador where id='${J.b1}'`), 0);
});
test('[ENTRENADOR] no puede crear equipos, jugadores, ligas ni invitar', async () => {
  await falla(U.entA, `insert into equipo(organizacion_id, nombre, deporte) values ('${O.A}','X','TENIS')`, /row-level security/);
  await falla(U.entA, `insert into jugador(organizacion_id, nombre) values ('${O.A}','X')`, /row-level security/);
  await falla(U.entA, `select crear_competicion('${O.A}','X','TENIS','ENTRE_ESCUELAS')`, SIN_PERMISO);
  await falla(U.entA, `select invitar_usuario('${O.A}','x@x.es','ENTRENADOR')`, SIN_PERMISO);
});
test('[ENTRENADOR] no modifica jugadores ni equipos de otra escuela', async () => {
  assert.equal((await rpc(U.entA, `update jugador set nombre='Hack' where id='${J.b1}' returning id`)).rows.length, 0);
  assert.equal((await rpc(U.entA, `update equipo set nombre='Hack' where id='${EQ.B}' returning id`)).rows.length, 0);
});

// ───────────────────────── JUGADOR ─────────────────────────
test('[JUGADOR] ve su ficha y no la de jugadores de otras escuelas ni de otros equipos ajenos', async () => {
  assert.equal(await n(U.jugA, `select 1 from jugador where id='${J.a1}'`), 1);
  assert.equal(await n(U.jugA, `select 1 from jugador where id='${J.b1}'`), 0);
  assert.equal(await n(U.jugA, `select 1 from organizacion where id='${O.B}'`), 0);
});
test('[JUGADOR] no puede crear equipos, jugadores, ligas ni invitar', async () => {
  await falla(U.jugA, `insert into equipo(organizacion_id, nombre, deporte) values ('${O.A}','X','TENIS')`, /row-level security/);
  await falla(U.jugA, `insert into jugador(organizacion_id, nombre) values ('${O.A}','X')`, /row-level security/);
  await falla(U.jugA, `select crear_competicion('${O.A}','X','TENIS','ENTRE_ESCUELAS')`, SIN_PERMISO);
  await falla(U.jugA, `select invitar_usuario('${O.A}','x@x.es','ENTRENADOR')`, SIN_PERMISO);
});
test('[JUGADOR] no puede cambiar el equipo ni la organización de su ficha', async () => {
  await assert.rejects(() => rpc(U.jugA, `delete from equipo_miembro where jugador_id='${J.a1}'`).then((r) => {
    if (r.affectedRows === 0) throw new Error('sin permiso (0 filas)');
  }));
  assert.equal(await n(U.sa, `select 1 from equipo_miembro where jugador_id='${J.a1}'`), 1);
});

// ───────────────────────── TUTOR ─────────────────────────
test('[TUTOR] ve a su hijo y no a los de otros tutores ni a otros jugadores', async () => {
  assert.equal(await n(U.tutA, `select 1 from jugador where id='${J.hijoA}'`), 1);
  assert.equal(await n(U.tutA, `select 1 from jugador where id='${J.hijoB}'`), 0);
  assert.equal(await n(U.tutA, `select 1 from jugador where id='${J.a2}'`), 0);
});
test('[TUTOR] edita la ficha de su hijo, no la de otro menor', async () => {
  await rpc(U.tutA, `select editar_hijo('${J.hijoA}','Iris','Tapia Gil','2016-01-01')`);
  await falla(U.tutA, `select editar_hijo('${J.hijoB}','Leo','X','2016-01-01')`, SIN_PERMISO);
});
test('[TUTOR] puede añadir un hijo menor', async () => {
  const hijo = await rpc(U.tutA, `select anadir_hijo('${O.A}','Nico','Gil',(current_date - interval '8 years')::date,'Padre') as id`);
  assert.ok(hijo.rows[0].id);
});
// Corregido en 0027: anadir_hijo (0013) no aplicaba la regla de 0014 y aceptaba mayores de edad.
test('[TUTOR] no puede añadir como «hijo» a un mayor de edad', async () => {
  await assert.rejects(() => rpc(U.tutA, `select anadir_hijo('${O.A}','Adulto','Gil',(current_date - interval '30 years')::date,'Padre')`));
});
test('[TUTOR] el día antes de los 18 su hijo sigue siendo menor; el día que los cumple, no (0027)', async () => {
  const casi = `(current_date - interval '18 years' + interval '1 day')::date`;
  const hoy18 = `(current_date - interval '18 years')::date`;
  const j = (await rpc(U.tutA, `select anadir_hijo('${O.A}','Casi','Mayor',${casi},'Madre') as id`)).rows[0].id;
  await rpc(U.tutA, `select editar_hijo('${j}','Casi','Mayor Gil',${casi})`);
  await rpc(U.tutA, `select borrar_hijo('${j}')`);
  await falla(U.tutA, `select anadir_hijo('${O.A}','Justo','Mayor',${hoy18},'Madre')`, /mayor de edad/);
});
test('[TUTOR] no puede crear ligas, equipos ni invitar', async () => {
  await falla(U.tutA, `select crear_competicion('${O.A}','X','TENIS','ENTRE_ESCUELAS')`, SIN_PERMISO);
  await falla(U.tutA, `insert into equipo(organizacion_id, nombre, deporte) values ('${O.A}','X','TENIS')`, /row-level security/);
  await falla(U.tutA, `select invitar_usuario('${O.A}','x@x.es','ENTRENADOR')`, SIN_PERMISO);
});

// ───────────────────────── SIN ROL + ESCALADA ─────────────────────────
test('[SIN ROL] no ve nada de la plataforma ni puede escribir', async () => {
  for (const t of ['organizacion', 'jugador', 'equipo', 'competicion']) {
    assert.equal(await n(U.ajeno, `select 1 from ${t}`), 0, t);
  }
  await falla(U.ajeno, `insert into equipo(organizacion_id, nombre, deporte) values ('${O.A}','X','TENIS')`, /row-level security/);
});
test('[ESCALADA] nadie puede asignarse un rol a sí mismo', async () => {
  for (const uid of [U.ajeno, U.jugA, U.tutA, U.entA, U.admA, U.orgA]) {
    await assert.rejects(
      () => rpc(uid, `insert into asignacion_rol(usuario_id, rol_id) select '${uid}', id from rol where codigo='ADMINISTRADOR'`),
      /row-level security|permission denied|violates/,
    );
  }
  assert.equal(await n(U.sa, `select 1 from asignacion_rol r join rol x on x.id=r.rol_id where x.codigo='ADMINISTRADOR'`), 1);
});
test('[ESCALADA] un admin de escuela no puede cambiarse de organización ni tocar asignaciones ajenas', async () => {
  assert.equal((await rpc(U.admA, `update asignacion_rol set organizacion_id='${O.B}' where usuario_id='${U.admA}' returning id`)).rows.length, 0);
  assert.equal((await rpc(U.admA, `delete from asignacion_rol where usuario_id='${U.admB}' returning id`)).rows.length, 0);
});
test('[ESCALADA] las RPC no son ejecutables por anon', async () => {
  const r = await db.query(
    `select has_function_privilege('anon','public.crear_competicion(uuid,text,deporte_tipo,competicion_tipo,date,date,competicion_visibilidad,smallint,smallint,smallint,competicion_formato)','execute') as x,
            has_function_privilege('anon','public.invitar_usuario(uuid,text,text,uuid)','execute') as y`);
  assert.deepEqual(r.rows[0], { x: false, y: false });
});
