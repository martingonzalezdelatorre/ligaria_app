// Pruebas de 0025: apuntarse a un partido, convocar y aprobar la convocatoria.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { nuevaBD, como } from './harness.js';

const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const ADM = id(1), ENT = id(2), TUTOR = id(3), OTRO = id(4), MENOR = id(5);
const O = id(101), A = id(201), B = id(202), COMP = id(401), CAT = id(402);
const LEO = id(301), NOA = id(302);
let db, ENC;

const run = (uid, sql) => como(db, uid, async (q) => (await q(sql)).rows);
const ver = (uid) => run(uid, 'select nombre_mostrado, convocado, asiste, puede_responder from v_convocatorias order by 1');
const responder = (uid, j, asiste) => run(uid, `select responder_convocatoria('${ENC}','${j}',${asiste})`);
const convocar = (uid, lista) =>
  run(uid, `select convocar('${ENC}','${A}', array[${lista.map((x) => `'${x}'`).join(',')}]::uuid[])`);
const avisos = async (uid) =>
  (await db.query(`select titulo from notificacion where usuario_id = '${uid}' and tipo = 'convocatoria'`)).rows
    .map((r) => r.titulo);

before(async () => {
  db = await nuevaBD();
  const users = [ADM, ENT, TUTOR, OTRO, MENOR].map((u, i) => `('${u}','u${i}@x.es')`).join(',');
  await db.exec(`
    insert into auth.users(id, email) values ${users};
    insert into organizacion(id, tipo, nombre) values ('${O}','ESCUELA','Escuela');
    insert into asignacion_rol(usuario_id, rol_id, organizacion_id)
      select '${ADM}', id, '${O}' from rol where codigo = 'ADMIN_ESCUELAS';
    insert into equipo(id, organizacion_id, nombre, deporte) values ('${A}','${O}','A','TENIS'), ('${B}','${O}','B','TENIS');
    insert into jugador(id, organizacion_id, usuario_id, nombre, apellidos, fecha_nacimiento) values
      ('${LEO}','${O}','${MENOR}','Leo','Gómez','2016-01-01'), ('${NOA}','${O}',null,'Noa','Sanz','2016-01-01');
    insert into tutor_jugador(tutor_usuario_id, jugador_id) values ('${TUTOR}','${LEO}'), ('${OTRO}','${NOA}');
    insert into equipo_miembro(equipo_id, jugador_id) values ('${A}','${LEO}'), ('${A}','${NOA}');
    insert into entrenador_equipo(equipo_id, usuario_id) values ('${A}','${ENT}');
    insert into competicion(id, organizacion_id, organizador_id, nombre, deporte, tipo)
      values ('${COMP}','${O}','${ADM}','Liga','TENIS','ESCUELA');
    insert into categoria(id, competicion_id, nombre) values ('${CAT}','${COMP}','Única');
    insert into inscripcion(categoria_id, equipo_id, estado) values ('${CAT}','${A}','ACEPTADA'), ('${CAT}','${B}','ACEPTADA');
  `);
  await run(ADM, `select generar_calendario('${COMP}')`);
  ENC = (await db.query('select id from encuentro limit 1')).rows[0].id;
  await db.exec(`update encuentro set fecha_hora = now() + interval '5 days' where id = '${ENC}'`);
});

test('cada familia ve solo a su hijo; el entrenador, a todo el equipo', async () => {
  assert.deepEqual(await ver(TUTOR), [{ nombre_mostrado: 'Leo G.', convocado: false, asiste: null, puede_responder: true }]);
  assert.equal((await ver(ENT)).length, 2);
});

test('el tutor apunta a su hijo y el entrenador recibe el aviso', async () => {
  await responder(TUTOR, LEO, true);
  assert.equal((await ver(TUTOR))[0].asiste, true);
  assert.deepEqual(await avisos(ENT), ['Leo asistirá']);
});

test('no responde otra familia ni el propio menor', async () => {
  await assert.rejects(() => responder(OTRO, LEO, true), /sin permiso/);
  await assert.rejects(() => responder(MENOR, LEO, true), /sin permiso/);
  assert.equal((await ver(MENOR))[0].puede_responder, false);
});

test('solo el entrenador convoca; se avisa una vez a la familia, que confirma o rechaza', async () => {
  await assert.rejects(() => convocar(TUTOR, [LEO]), /sin permiso/);
  await convocar(ENT, [LEO]);
  await convocar(ENT, [LEO]);
  assert.deepEqual(await avisos(TUTOR), ['Leo: convocatoria por confirmar']);
  await responder(TUTOR, LEO, false);
  assert.deepEqual((await ver(TUTOR))[0], { nombre_mostrado: 'Leo G.', convocado: true, asiste: false, puede_responder: true });
  await convocar(ENT, []);
  assert.equal((await ver(TUTOR))[0].convocado, false);
});

test('al cambiar la fecha hay que volver a confirmar', async () => {
  await db.exec(`update encuentro set fecha_hora = now() + interval '9 days' where id = '${ENC}'`);
  assert.equal((await ver(TUTOR))[0].asiste, null);
});

test('un partido ya pasado no admite respuestas y la tabla no se toca directamente', async () => {
  await assert.rejects(() => run(TUTOR, 'select * from convocatoria'), /permission denied/);
  await db.exec(`update encuentro set fecha_hora = now() - interval '1 hour' where id = '${ENC}'`);
  await assert.rejects(() => responder(TUTOR, LEO, true), /ya no admite/);
  assert.equal((await ver(TUTOR)).length, 0);
});
