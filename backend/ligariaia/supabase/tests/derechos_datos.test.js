// Pruebas de 0028: consentimiento del tutor, exportar datos y supresión.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { nuevaBD, como } from './harness.js';

const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const TUTOR = id(1), OTRO = id(2), ADMIN = id(3), UNICO = id(4);
const O = id(101), EQ = id(201);
const MENOR = id(301), USADO = id(302), AJENO = id(303), MAYOR = id(304);
let db;
const run = (uid, sql) => como(db, uid, async (q) => (await q(sql)).rows);

before(async () => {
  db = await nuevaBD();
  await db.exec(`
    insert into auth.users(id, email) values ('${TUTOR}','t@x.es'), ('${OTRO}','o@x.es'), ('${ADMIN}','a@x.es'), ('${UNICO}','u@x.es');
    insert into organizacion(id, tipo, nombre) values ('${O}','ESCUELA','Escuela');
    insert into asignacion_rol(usuario_id, rol_id, organizacion_id)
      select '${ADMIN}', id, '${O}' from rol where codigo = 'ADMIN_ESCUELAS';
    insert into equipo(id, organizacion_id, nombre, deporte) values ('${EQ}','${O}','Alevín A','TENIS');
    insert into jugador(id, organizacion_id, nombre, apellidos, fecha_nacimiento) values
      ('${MENOR}','${O}','Leo','Gómez', current_date - interval '9 years'),
      ('${USADO}','${O}','Eva','Gómez', current_date - interval '10 years'),
      ('${AJENO}','${O}','Noa','Sanz', current_date - interval '9 years'),
      ('${MAYOR}','${O}','Max','Pons', current_date - interval '30 years');
    insert into tutor_jugador(tutor_usuario_id, jugador_id) values
      ('${TUTOR}','${MENOR}'), ('${TUTOR}','${USADO}'), ('${OTRO}','${AJENO}');
    insert into equipo_miembro(equipo_id, jugador_id) values ('${EQ}','${USADO}');
  `);
});

test('el tutor da y retira el consentimiento de su hijo; otro tutor no puede', async () => {
  await assert.rejects(() => run(OTRO, `select dar_consentimiento('${MENOR}')`), /sin permiso/);
  assert.deepEqual(await run(TUTOR, `select estado from v_consentimientos where jugador_id = '${MENOR}'`), [{ estado: 'pendiente' }]);
  await run(TUTOR, `select dar_consentimiento('${MENOR}')`);
  assert.deepEqual(await run(TUTOR, `select estado from v_consentimientos where jugador_id = '${MENOR}'`), [{ estado: 'otorgado' }]);
  await run(TUTOR, `select retirar_consentimiento('${MENOR}')`);
  assert.deepEqual(await run(TUTOR, `select estado from v_consentimientos where jugador_id = '${MENOR}'`), [{ estado: 'retirado' }]);
  await run(TUTOR, `select dar_consentimiento('${MENOR}')`);
});

test('la escuela ve el estado; un tutor ajeno no ve los menores de otros', async () => {
  const a = await run(ADMIN, 'select jugador_id, estado from v_consentimientos order by jugador_id');
  assert.deepEqual(a.map((r) => r.jugador_id), [MENOR, USADO, AJENO]);  // los mayores no aparecen
  assert.equal(a[0].estado, 'otorgado');
  assert.deepEqual((await run(OTRO, 'select jugador_id from v_consentimientos')).map((r) => r.jugador_id), [AJENO]);
});

test('no se puede escribir en consentimiento_tutor directamente ni dar consentimiento de un adulto', async () => {
  await assert.rejects(() => run(TUTOR, `insert into consentimiento_tutor(jugador_id) values ('${USADO}')`), /permission denied/);
  await db.exec(`insert into tutor_jugador(tutor_usuario_id, jugador_id) values ('${TUTOR}','${MAYOR}')`);
  await assert.rejects(() => run(TUTOR, `select dar_consentimiento('${MAYOR}')`), /mayor de edad/);
  await db.exec(`delete from tutor_jugador where jugador_id = '${MAYOR}'`);
});

test('exportar datos: el tutor obtiene los suyos y los de sus hijos; no los de otros', async () => {
  const [{ exportar_datos: d }] = await run(TUTOR, 'select exportar_datos()');
  assert.equal(d.cuenta.email, 't@x.es');
  assert.deepEqual(d.hijos.map((h) => h.ficha.nombre).sort(), ['Eva', 'Leo']);
  assert.equal(d.hijos.find((h) => h.ficha.nombre === 'Leo').consentimiento_tutor.retirado_en, null);
  assert.equal(d.hijos.find((h) => h.ficha.nombre === 'Eva').equipos[0].equipo, 'Alevín A');
  await assert.rejects(() => run(TUTOR, `select exportar_datos('${AJENO}')`), /sin permiso/);
  const [{ exportar_datos: a }] = await run(ADMIN, `select exportar_datos('${AJENO}')`);
  assert.equal(a.jugador.ficha.nombre, 'Noa');
});

test('anonimizar: borra la ficha sin uso y anonimiza la que ya consta en un equipo', async () => {
  await assert.rejects(() => run(OTRO, `select anonimizar_jugador('${MENOR}')`), /sin permiso/);
  await run(ADMIN, `select anonimizar_jugador('${MENOR}')`);
  assert.equal((await db.query(`select 1 from jugador where id = '${MENOR}'`)).rows.length, 0);
  // un partido ya jugado: se inserta saltando las claves foráneas para no montar toda la competición
  await db.exec(`set session_replication_role = replica; insert into partido_jugador values (gen_random_uuid(), '${USADO}', 'LOCAL'); set session_replication_role = origin;`);
  await run(TUTOR, `select anonimizar_jugador('${USADO}')`);
  const r = (await db.query(`select nombre, apellidos, fecha_nacimiento from jugador where id = '${USADO}'`)).rows;
  assert.deepEqual(r, [{ nombre: 'Jugador eliminado', apellidos: null, fecha_nacimiento: null }]);
  assert.equal((await db.query(`select 1 from tutor_jugador where jugador_id = '${USADO}'`)).rows.length, 0);
});

test('eliminar mi cuenta: borra usuario y datos; el único administrador no puede', async () => {
  await assert.rejects(() => run(ADMIN, 'select eliminar_mi_cuenta()'), /único administrador/);
  await run(OTRO, 'select eliminar_mi_cuenta()');
  assert.equal((await db.query(`select 1 from auth.users where id = '${OTRO}'`)).rows.length, 0);
  assert.equal((await db.query(`select 1 from usuario where id = '${OTRO}'`)).rows.length, 0);
  assert.equal((await db.query(`select 1 from jugador where id = '${AJENO}'`)).rows.length, 0); // su hijo sin uso
  await assert.rejects(() => run(null, 'select eliminar_mi_cuenta()'), /sin permiso/);
});

test('quien organiza ligas no puede borrar la cuenta', async () => {
  await db.exec(`insert into competicion(organizacion_id, organizador_id, nombre, tipo, deporte)
                 values ('${O}','${UNICO}','Liga','ESCUELA','TENIS')`);
  await assert.rejects(() => run(UNICO, 'select eliminar_mi_cuenta()'), /organizas ligas/);
});
