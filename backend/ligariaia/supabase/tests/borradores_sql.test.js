// RPC de borradores (0007): permisos, un borrador por usuario/alumno, caducidad y acceso restringido. Datos ficticios.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { nuevaBD, como } from './harness.js';

const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const U = { tutA: id(1), tutA2: id(2), sinRol: id(3), admA: id(4), tutB: id(5) };
const O = { A: id(101), B: id(102) };
const J = id(201);
let db;
const q = (sql, p) => db.query(sql, p).then((r) => r.rows);
const guardar = (u, o, j, b64 = 'AAEC', paso = 1) =>
  q('select public.guardar_borrador_servidor($1, $2, $3, $4, 1::smallint, $5::smallint) e', [u, o, j, b64, paso]).then((r) => r[0].e);
const leer = (u, o, j) => q('select public.leer_borrador_servidor($1, $2, $3) b', [u, o, j]).then((r) => r[0].b);

before(async () => {
  db = await nuevaBD();
  const users = Object.values(U).map((u, i) => `('${u}', 'u${i}@x.test')`).join(',');
  await db.exec(`
    insert into auth.users(id, email) values ${users};
    insert into organizacion(id, tipo, nombre) values ('${O.A}','ESCUELA','Escuela A'), ('${O.B}','ESCUELA','Escuela B');
    insert into asignacion_rol(usuario_id, rol_id, organizacion_id)
      select v.u::uuid, r.id, v.o::uuid from (values
        ('${U.tutA}','TUTOR','${O.A}'), ('${U.tutA2}','TUTOR','${O.A}'), ('${U.admA}','ADMIN_ESCUELAS','${O.A}'), ('${U.tutB}','TUTOR','${O.B}')
      ) v(u, c, o) join rol r on r.codigo = v.c;
    insert into jugador(id, organizacion_id, nombre, apellidos) values ('${J}','${O.A}','Alumno','Ficticio');
    insert into tutor_jugador(tutor_usuario_id, jugador_id) values ('${U.tutA}','${J}');
  `);
});

test('guardar y leer: un borrador por usuario, escuela y alumno; reguardar lo actualiza', async () => {
  await guardar(U.tutA, O.A, null, 'AAEC', 2);
  await guardar(U.tutA, O.A, null, 'AwQF', 5);
  await guardar(U.tutA, O.A, J);
  assert.equal((await q(`select count(*)::int n from borrador_inscripcion`))[0].n, 2);
  const b = await leer(U.tutA, O.A, null);
  assert.equal(b.paso, 5);
  assert.equal(b.payload_b64, 'AwQF');
  assert.equal(await leer(U.tutA2, O.A, null), null, 'el borrador es del usuario');
});

test('permisos: sin rol, otra escuela o alumno ajeno → SIN_PERMISO', async () => {
  await assert.rejects(() => guardar(U.sinRol, O.A, null), /SIN_PERMISO/);
  await assert.rejects(() => guardar(U.tutA, O.B, null), /SIN_PERMISO/);
  await assert.rejects(() => guardar(U.tutA2, O.A, J), /SIN_PERMISO/);
  await assert.rejects(() => guardar(U.tutB, O.B, J), /SIN_PERMISO/);
  await guardar(U.admA, O.A, J); // la administración sí
});

test('caducidad: según config_escuela.borrador_dias; los caducados no se devuelven y se eliminan', async () => {
  await db.exec(`insert into config_escuela(organizacion_id, borrador_dias) values ('${O.A}', 10)`);
  await guardar(U.tutA, O.A, null);
  const dias = (await q(`select round(extract(epoch from (expira_en - now())) / 86400)::int d from borrador_inscripcion where usuario_id = '${U.tutA}' and jugador_id is null`))[0].d;
  assert.equal(dias, 10);
  await db.exec(`update borrador_inscripcion set expira_en = now() - interval '1 minute' where usuario_id = '${U.tutA}' and jugador_id is null`);
  assert.equal(await leer(U.tutA, O.A, null), null);
  assert.equal((await q(`select count(*)::int n from borrador_inscripcion where usuario_id = '${U.tutA}' and jugador_id is null`))[0].n, 0);
});

test('borrar solo elimina el borrador del propio usuario', async () => {
  await guardar(U.tutA, O.A, null);
  await guardar(U.tutA2, O.A, null);
  await q(`select public.borrar_borrador_servidor('${U.tutA}', '${O.A}', null)`);
  assert.equal(await leer(U.tutA, O.A, null), null);
  assert.ok(await leer(U.tutA2, O.A, null));
});

test('ni los usuarios de la API ni nadie con rol authenticated acceden a borradores ni a las RPC', async () => {
  for (const u of [U.tutA, U.admA]) {
    await assert.rejects(() => como(db, u, (c) => c('select * from borrador_inscripcion')), /permission denied/);
    await assert.rejects(() => como(db, u, (c) => c(`select public.leer_borrador_servidor('${u}', '${O.A}', null)`)), /permission denied/);
    await assert.rejects(() => como(db, u, (c) => c(`select public.guardar_borrador_servidor('${u}', '${O.A}', null, 'AAEC', 1::smallint, 1::smallint)`)), /permission denied/);
  }
});
