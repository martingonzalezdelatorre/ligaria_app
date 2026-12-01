// Pruebas de 0024: avisos de entrenos, equipos de mis hijos y edición/borrado de sus fichas.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { nuevaBD, como } from './harness.js';

const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const TUTOR = id(1), ENT = id(2), OTRO = id(3), O = id(101), EQ = id(201);
const ENEQUIPO = id(301), SUELTO = id(302), AJENO = id(303), COMPARTIDO = id(304);
let db;

const run = (uid, sql) => como(db, uid, async (q) => (await q(sql)).rows);
const avisos = async (uid) =>
  (await db.query(`select titulo, cuerpo from notificacion where usuario_id = '${uid}' and tipo = 'entreno'`)).rows;

before(async () => {
  db = await nuevaBD();
  await db.exec(`
    insert into auth.users(id, email) values ('${TUTOR}','t@x.es'), ('${ENT}','e@x.es'), ('${OTRO}','o@x.es');
    insert into organizacion(id, tipo, nombre) values ('${O}','ESCUELA','Escuela');
    insert into equipo(id, organizacion_id, nombre, deporte) values ('${EQ}','${O}','Alevín A','TENIS');
    insert into jugador(id, organizacion_id, nombre, apellidos, fecha_nacimiento) values
      ('${ENEQUIPO}','${O}','Leo','Gómez','2016-01-01'), ('${SUELTO}','${O}','Eva','Gómez','2018-01-01'),
      ('${AJENO}','${O}','Noa','Sanz','2016-01-01'), ('${COMPARTIDO}','${O}','Iu','Gómez','2017-01-01');
    insert into tutor_jugador(tutor_usuario_id, jugador_id) values
      ('${TUTOR}','${ENEQUIPO}'), ('${TUTOR}','${SUELTO}'), ('${TUTOR}','${COMPARTIDO}'),
      ('${OTRO}','${COMPARTIDO}'), ('${OTRO}','${AJENO}');
    insert into equipo_miembro(equipo_id, jugador_id) values ('${EQ}','${ENEQUIPO}'), ('${EQ}','${AJENO}');
    insert into entrenador_equipo(equipo_id, usuario_id) values ('${EQ}','${ENT}');
  `);
});

test('crear, cambiar y cancelar un entreno avisa a las familias, no a quien lo hace', async () => {
  await run(ENT, `insert into entreno(equipo_id, fecha_hora, lugar) values ('${EQ}', now() + interval '3 days', 'Pista 1')`);
  await run(ENT, `update entreno set lugar = 'Pista 2'`);
  await run(ENT, `update entreno set lugar = 'Pista 2'`); // sin cambios: no avisa
  await run(ENT, `delete from entreno`);
  const a = await avisos(TUTOR);
  assert.deepEqual(a.map((x) => x.titulo).sort(), ['Entreno cancelado', 'Entreno modificado', 'Nuevo entreno']);
  assert.match(a[0].cuerpo, /^Alevín A: .* · Pista/);
  assert.equal((await avisos(ENT)).length, 0);
});

test('un entreno pasado no genera avisos', async () => {
  const antes = (await avisos(TUTOR)).length;
  await run(ENT, `insert into entreno(equipo_id, fecha_hora) values ('${EQ}', now() - interval '3 days')`);
  await run(ENT, `delete from entreno`);
  assert.equal((await avisos(TUTOR)).length, antes);
});

test('cada tutor ve en qué equipos juegan sus hijos, no los de otros', async () => {
  assert.deepEqual((await run(TUTOR, 'select nombre, relacion from v_mis_jugadores_equipo')),
    [{ nombre: 'Leo', relacion: 'tutor' }]);
});

test('el tutor corrige la ficha de su hijo, no la de otros', async () => {
  const editar = (uid, j, nombre, fecha) => run(uid, `select editar_hijo('${j}','${nombre}','Gómez','${fecha}')`);
  await editar(TUTOR, ENEQUIPO, 'Leonardo', '2016-01-01');
  await editar(TUTOR, SUELTO, 'Eva', '2017-05-05'); // sin equipo: puede cambiar la fecha
  await assert.rejects(() => editar(TUTOR, ENEQUIPO, 'Leo', '2014-01-01'), /la cambia la escuela/);
  await assert.rejects(() => editar(TUTOR, SUELTO, 'Eva', '1990-01-01'), /no válida/);
  await assert.rejects(() => editar(TUTOR, AJENO, 'X', '2016-01-01'), /sin permiso/);
});

test('solo se elimina una ficha sin uso y de un único tutor', async () => {
  const borrar = (j) => run(TUTOR, `select borrar_hijo('${j}')`);
  await assert.rejects(() => borrar(ENEQUIPO), /ficha en uso/);
  await assert.rejects(() => borrar(COMPARTIDO), /ficha en uso/);
  await assert.rejects(() => borrar(AJENO), /sin permiso/);
  await borrar(SUELTO);
  assert.equal((await db.query(`select 1 from jugador where id = '${SUELTO}'`)).rows.length, 0);
});
