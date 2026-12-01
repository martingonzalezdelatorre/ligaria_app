// Pruebas de 0023: juegos por set y sets por partido, en tenis y en pádel.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { nuevaBD, como } from './harness.js';

const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const ADM = id(1), OTRO = id(2), O = id(101);
const COMP = { PADEL: id(201), TENIS: id(202) };
const enc = {};
let db;

const como_ = (uid, sql) => como(db, uid, (q) => q(sql));
const registrar = (deporte, sets) =>
  como_(ADM, `select registrar_resultado('${enc[deporte]}',
    '${JSON.stringify({ incomparecencia: null, partidos: [{ orden: 1, local: [], visitante: [], sets }] })}')`);
const reglas = (deporte, j, s, st = false, uid = ADM) =>
  como_(uid, `select configurar_marcador('${COMP[deporte]}', ${j}, ${s}, ${st})`);
const limpiar = () => db.exec(`delete from set_partido; update encuentro set estado = 'PROGRAMADO'`);

before(async () => {
  db = await nuevaBD();
  await db.exec(`
    insert into auth.users(id, email) values ('${ADM}', 'a@x.es'), ('${OTRO}', 'b@x.es');
    insert into organizacion(id, tipo, nombre) values ('${O}','ESCUELA','Escuela');
    insert into asignacion_rol(usuario_id, rol_id, organizacion_id)
      select '${ADM}', id, '${O}' from rol where codigo = 'ADMIN_ESCUELAS';
  `);
  let n = 300;
  for (const [deporte, comp] of Object.entries(COMP)) {
    const cat = id(++n);
    await db.exec(`
      insert into competicion(id, organizacion_id, organizador_id, nombre, deporte, tipo)
        values ('${comp}','${O}','${ADM}','${deporte}','${deporte}','ESCUELA');
      insert into categoria(id, competicion_id, nombre) values ('${cat}','${comp}','Única');
    `);
    for (const nombre of ['A', 'B', 'C']) {
      const eq = id(++n);
      await db.exec(`
        insert into equipo(id, organizacion_id, nombre, deporte) values ('${eq}','${O}','${deporte} ${nombre}','${deporte}');
        insert into inscripcion(categoria_id, equipo_id, estado) values ('${cat}','${eq}','ACEPTADA');
      `);
    }
    await como_(ADM, `select generar_calendario('${comp}')`);
    enc[deporte] = (await db.query(
      `select e.id from encuentro e join jornada j on j.id = e.jornada_id
        where j.categoria_id = '${cat}' order by j.numero limit 1`)).rows[0].id;
  }
});

test('sin reglas se admite cualquier marcador', async () => {
  await registrar('TENIS', [[8, 2]]);
  await limpiar();
});

test('solo quien gestiona la competición fija las reglas', async () => {
  await assert.rejects(() => reglas('TENIS', 6, 3, false, OTRO), /sin permiso/);
});

for (const deporte of ['TENIS', 'PADEL']) {
  test(`${deporte}: al mejor de 3 sets a 6 juegos`, async () => {
    await limpiar();
    await reglas(deporte, 6, 3);
    for (const [sets, motivo] of [
      [[[8, 2], [6, 0]], /set a 6/],
      [[[6, 5], [6, 0]], /set a 6/],
      [[[6, 4]], /faltan sets/],
      [[[6, 4], [6, 4], [6, 4]], /sobran sets/],
    ]) {
      await assert.rejects(() => registrar(deporte, sets), motivo);
    }
    await registrar(deporte, [[7, 6], [4, 6], [7, 5]]);
  });
}

test('con resultados ya no se cambian las reglas', async () => {
  await assert.rejects(() => reglas('PADEL', 4, 1), /ya hay resultados/);
});

test('sets cortos a 4, set único a 9 y super tie-break', async () => {
  await limpiar();
  await reglas('TENIS', 4, 1);
  await assert.rejects(() => registrar('TENIS', [[6, 4]]), /set a 4/);
  await registrar('TENIS', [[5, 4]]);
  await limpiar();
  await reglas('TENIS', 9, 1);
  await registrar('TENIS', [[9, 8]]);
  await limpiar();
  await reglas('TENIS', 6, 3, true);
  await assert.rejects(() => registrar('TENIS', [[6, 4], [4, 6], [6, 3]]), /super tie-break/);
  await registrar('TENIS', [[6, 4], [4, 6], [10, 8]]);
});
