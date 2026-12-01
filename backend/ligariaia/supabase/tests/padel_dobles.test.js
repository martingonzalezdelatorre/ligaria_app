// Pruebas de 0022: en pádel todos los partidos son dobles; en tenis no cambia nada.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { nuevaBD, como } from './harness.js';

const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const ADM = id(1), O = id(101);
const COMP = { PADEL: id(201), TENIS: id(202) };
let db;

const tipos = async (deporte) =>
  (await db.query(
    `select p.tipo::text as tipo from partido p join encuentro e on e.id = p.encuentro_id
       join jornada j on j.id = e.jornada_id join categoria ca on ca.id = j.categoria_id
      where ca.competicion_id = '${COMP[deporte]}' order by p.orden`,
  )).rows.map((r) => r.tipo);

before(async () => {
  db = await nuevaBD();
  await db.exec(`
    insert into auth.users(id, email) values ('${ADM}', 'a@x.es');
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
    for (const nombre of ['A', 'B']) {
      const eq = id(++n);
      await db.exec(`
        insert into equipo(id, organizacion_id, nombre, deporte) values ('${eq}','${O}','${deporte} ${nombre}','${deporte}');
        insert into inscripcion(categoria_id, equipo_id, estado) values ('${cat}','${eq}','ACEPTADA');
      `);
    }
    await como(db, ADM, (q) => q(`select generar_calendario('${comp}')`));
  }
});

test('pádel: el encuentro generado son tres dobles', async () => {
  assert.deepEqual(await tipos('PADEL'), ['DOBLES', 'DOBLES', 'DOBLES']);
});

test('tenis: sigue con dos individuales y un dobles', async () => {
  assert.deepEqual(await tipos('TENIS'), ['INDIVIDUAL', 'INDIVIDUAL', 'DOBLES']);
});

test('pádel: no se puede convertir un partido en individual', async () => {
  await db.exec(`update partido set tipo = 'INDIVIDUAL'`);
  assert.deepEqual(await tipos('PADEL'), ['DOBLES', 'DOBLES', 'DOBLES']);
});
