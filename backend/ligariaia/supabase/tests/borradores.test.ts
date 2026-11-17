// Borradores (Edge Function): cifrado completo, ownership por usuario y errores sin datos. Datos ficticios.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { gestionarBorrador } from '../functions/borrador-inscripcion/borrador.ts';
import { clavesDeEntorno, descifrar } from '../functions/guardar-inscripcion/cifrado.ts';

const b64 = (n: number) => Buffer.from(crypto.getRandomValues(new Uint8Array(n))).toString('base64');
const claves = clavesDeEntorno((k) => ({ INSCRIPCION_CLAVE_ACTUAL: '1', INSCRIPCION_CLAVE_V1: b64(32) } as any)[k]);
const ORG = '00000000-0000-0000-0000-000000000101';
const J = '00000000-0000-0000-0000-000000000201';
const U1 = 'u1', U2 = 'u2';

// Almacén en memoria con las mismas claves que la BD: (usuario, org, jugador)
function almacen() {
  const m = new Map<string, any>();
  const k = (u: string, o: string, j: string | null) => `${u}|${o}|${j}`;
  return {
    m,
    deps: {
      claves,
      guardar: async (a: any) => {
        if (a.org !== ORG) return { expiraEn: null, error: 'SIN_PERMISO' };
        m.set(k(a.usuario, a.org, a.jugador), { payload_b64: a.payloadB64, key_version: a.keyVersion, paso: a.paso, expira_en: '2026-12-01T00:00:00Z' });
        return { expiraEn: '2026-12-01T00:00:00Z', error: null };
      },
      leer: async (u: string, o: string, j: string | null) => ({ data: m.get(k(u, o, j)) ?? null, error: null }),
      borrar: async (u: string, o: string, j: string | null) => { m.delete(k(u, o, j)); return { error: null }; },
    },
  };
}
const datos = { alumno: { nombre: 'Alumno', apellidos: 'Ficticio' }, salud: { alergias: { texto: 'ALERGIA-SECRETA-PRUEBA' } }, pago: { iban: 'ES9121000418450200051332' } };

test('guardar → obtener: el borrador vuelve íntegro, solo para su usuario', async () => {
  const { deps } = almacen();
  let r = await gestionarBorrador(U1, { accion: 'guardar', organizacion_id: ORG, jugador_id: null, paso: 3, datos }, deps);
  assert.equal(r.status, 200);
  r = await gestionarBorrador(U1, { accion: 'obtener', organizacion_id: ORG, jugador_id: null }, deps);
  assert.deepEqual(r.body.borrador.datos, datos);
  assert.equal(r.body.borrador.paso, 3);
  r = await gestionarBorrador(U2, { accion: 'obtener', organizacion_id: ORG, jugador_id: null }, deps);
  assert.deepEqual(r.body, { borrador: null }, 'otro usuario no ve el borrador');
  r = await gestionarBorrador(U1, { accion: 'obtener', organizacion_id: ORG, jugador_id: J }, deps);
  assert.deepEqual(r.body, { borrador: null }, 'un borrador por alumno');
});

test('privacidad: lo que llega al almacén está cifrado entero (nada en claro) y se descifra solo con la clave', async () => {
  const { deps, m } = almacen();
  await gestionarBorrador(U1, { accion: 'guardar', organizacion_id: ORG, paso: 1, datos }, deps);
  const fila = [...m.values()][0];
  const crudo = Buffer.from(fila.payload_b64, 'base64').toString('latin1');
  for (const secreto of ['ALERGIA-SECRETA-PRUEBA', 'ES9121000418450200051332', 'Ficticio', 'alergias']) {
    assert.ok(!fila.payload_b64.includes(secreto) && !crudo.includes(secreto), secreto);
  }
  assert.equal(JSON.parse(await descifrar(claves, fila.payload_b64, fila.key_version, 'borrador')).alumno.nombre, 'Alumno');
  // no se puede usar un borrador como si fuera salud
  await assert.rejects(() => descifrar(claves, fila.payload_b64, fila.key_version, 'salud'));
});

test('borrar elimina el borrador', async () => {
  const { deps } = almacen();
  await gestionarBorrador(U1, { accion: 'guardar', organizacion_id: ORG, paso: 2, datos }, deps);
  assert.equal((await gestionarBorrador(U1, { accion: 'borrar', organizacion_id: ORG }, deps)).status, 200);
  assert.deepEqual((await gestionarBorrador(U1, { accion: 'obtener', organizacion_id: ORG }, deps)).body, { borrador: null });
});

test('entradas inválidas se rechazan (acción, ids, paso, tamaño)', async () => {
  const { deps } = almacen();
  for (const mal of [null, [], 'x', {}, { accion: 'otra', organizacion_id: ORG }, { accion: 'guardar', organizacion_id: 'no-uuid', paso: 1, datos },
    { accion: 'guardar', organizacion_id: ORG, jugador_id: 'x', paso: 1, datos }, { accion: 'guardar', organizacion_id: ORG, paso: 0, datos },
    { accion: 'guardar', organizacion_id: ORG, paso: 1, datos: [] }, { accion: 'guardar', organizacion_id: ORG, paso: 1 },
    { accion: 'guardar', organizacion_id: ORG, paso: 1, datos: { x: 'a'.repeat(300 * 1024) } }]) {
    assert.equal((await gestionarBorrador(U1, mal, deps)).status, 400, JSON.stringify(mal)?.slice(0, 60));
  }
});

test('errores: SIN_PERMISO se traspasa; cualquier otro fallo es genérico y sin datos', async () => {
  const { deps } = almacen();
  let r = await gestionarBorrador(U1, { accion: 'guardar', organizacion_id: '00000000-0000-0000-0000-000000000999', paso: 1, datos }, deps);
  assert.deepEqual([r.status, r.body], [403, { error: 'SIN_PERMISO' }]);
  r = await gestionarBorrador(U1, { accion: 'obtener', organizacion_id: ORG }, { ...deps, leer: async () => ({ data: null, error: 'fallo con (12345678Z)' }) });
  assert.deepEqual([r.status, r.body], [500, { error: 'ERROR_INTERNO' }]);
  // un borrador corrupto no se devuelve ni revela contenido
  r = await gestionarBorrador(U1, { accion: 'obtener', organizacion_id: ORG }, { ...deps,
    leer: async () => ({ data: { payload_b64: Buffer.from('basura-no-cifrada-123456').toString('base64'), key_version: 1, paso: 1, expira_en: 'x' }, error: null }) });
  assert.deepEqual([r.status, r.body], [500, { error: 'ERROR_INTERNO' }]);
});

test('logs: gestionar borradores no escribe datos en consola', async () => {
  const salida: string[] = [];
  const orig = { log: console.log, info: console.info, warn: console.warn, error: console.error, debug: console.debug };
  for (const k of Object.keys(orig)) (console as any)[k] = (...a: any[]) => salida.push(a.map(String).join(' '));
  try {
    const { deps } = almacen();
    await gestionarBorrador(U1, { accion: 'guardar', organizacion_id: ORG, paso: 1, datos }, deps);
    await gestionarBorrador(U1, { accion: 'obtener', organizacion_id: ORG }, deps);
  } finally { Object.assign(console, orig); }
  for (const s of ['ALERGIA-SECRETA-PRUEBA', 'ES91', 'Ficticio']) assert.ok(!salida.join('\n').includes(s), s);
});
