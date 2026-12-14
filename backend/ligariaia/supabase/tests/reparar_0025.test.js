import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { nuevaBD } from './harness.js';
const sql = readFileSync(new URL('../reparar_0025_convocatorias.sql', import.meta.url), 'utf8');
test('la reparación de la 0025 es repetible y restaura la tabla perdida sin tocar puede_responder (0027)', async () => {
  const db = await nuevaBD();
  const def = async () => (await db.query(`select pg_get_functiondef('app.puede_responder(uuid)'::regprocedure) d`)).rows[0].d;
  const antes = await def();
  await db.exec(sql);                                  // con todo ya aplicado
  await db.exec('drop table public.convocatoria cascade'); // el estado del usuario: falta la tabla
  await db.exec(sql);
  assert.ok((await db.query(`select to_regclass('public.convocatoria') t, to_regclass('public.v_convocatorias') v`)).rows[0].t);
  assert.equal(await def(), antes);
});
