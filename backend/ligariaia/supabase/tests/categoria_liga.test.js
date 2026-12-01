// Pruebas de 0026: una liga con categoría de edad solo admite equipos de esa categoría.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { nuevaBD, como } from './harness.js';

const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const ADM = id(1), O = id(101), COMP = id(201), LIBRE = id(202);
const ALEVIN = id(301), CADETE = id(302), SIN = id(303);
let db;

const inscribir = (comp, equipo) =>
  como(db, ADM, (q) => q(`select inscribir_equipo('${comp}', '${equipo}')`));

before(async () => {
  db = await nuevaBD();
  await db.exec(`
    insert into auth.users(id, email) values ('${ADM}', 'a@x.es');
    insert into organizacion(id, tipo, nombre) values ('${O}','ESCUELA','Escuela');
    insert into asignacion_rol(usuario_id, rol_id, organizacion_id)
      select '${ADM}', id, '${O}' from rol where codigo = 'ADMIN_ESCUELAS';
    insert into equipo(id, organizacion_id, nombre, deporte, categoria) values
      ('${ALEVIN}','${O}','Alevín','TENIS','ALEVIN'),
      ('${CADETE}','${O}','Cadete','TENIS','CADETE'),
      ('${SIN}','${O}','Antiguo','TENIS', null);
  `);
  for (const [comp, categoria] of [[COMP, `'ALEVIN'`], [LIBRE, 'null']]) {
    await db.exec(`
      insert into competicion(id, organizacion_id, organizador_id, nombre, deporte, tipo, estado, categoria_equipo)
        values ('${comp}','${O}','${ADM}','${comp}','TENIS','ESCUELA','INSCRIPCION_ABIERTA', ${categoria});
      insert into categoria(competicion_id, nombre) values ('${comp}','Única');
    `);
  }
});

test('se rechazan equipos de otra categoría o sin categoría', async () => {
  await assert.rejects(inscribir(COMP, CADETE), /categoría del equipo no coincide/);
  await assert.rejects(inscribir(COMP, SIN), /categoría del equipo no coincide/);
});

test('se admite un equipo de la categoría de la liga', async () => {
  await inscribir(COMP, ALEVIN);
});

test('una liga sin categoría admite cualquier equipo', async () => {
  await inscribir(LIBRE, CADETE);
  await inscribir(LIBRE, SIN);
});

test('no se puede cambiar la categoría dejando equipos de otra dentro', async () => {
  await assert.rejects(
    db.exec(`update competicion set categoria_equipo = 'CADETE' where id = '${COMP}'`),
    /categoría del equipo no coincide/,
  );
});

test('las vistas exponen la categoría de la liga', async () => {
  const { rows } = await como(db, ADM, (q) =>
    q(`select categoria_equipo from v_ligas where id = '${COMP}'`));
  assert.equal(rows[0].categoria_equipo, 'ALEVIN');
});
