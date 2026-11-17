// Roles y permisos de la inscripción, de extremo a extremo: Edge Function de guardado (validar + cifrar) → RPC en
// PGlite → Edge Function de lectura (filtrado en servidor). Solo datos ficticios.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { nuevaBD, como } from './harness.js';
import { guardarInscripcion } from '../functions/guardar-inscripcion/guardar.ts';
import { derechosAlumno } from '../functions/derechos-alumno/derechos.ts';
import { clavesDeEntorno } from '../functions/guardar-inscripcion/cifrado.ts';

const b64 = (n: number) => Buffer.from(crypto.getRandomValues(new Uint8Array(n))).toString('base64');
const claves = clavesDeEntorno((k) => ({ INSCRIPCION_CLAVE_ACTUAL: '1', INSCRIPCION_CLAVE_V1: b64(32) } as any)[k]);
const id = (n: number) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const U = { admA: id(1), admB: id(2), tutA: id(3), tutA2: id(4), tutB: id(5), entA: id(6), entA2: id(7), entB: id(8), sup: id(9) };
const O = { A: id(101), B: id(102) };
const EQ = { g1: id(301), g2: id(302), gB: id(303) };
let db: any;
let I: string; // inscripción de la familia A
const sup = (sql: string, p?: any[]) => db.query(sql, p).then((r: any) => r.rows);

const rpcGuardar = async (u: string, p: any) => {
  try { const r = await db.query('select public.guardar_inscripcion_servidor($1, $2::jsonb) r', [u, JSON.stringify(p)]); return { data: r.rows[0].r, error: null }; }
  catch (e: any) { return { data: null, error: { message: e.message } }; }
};
const llamar = (fn: string) => async (u: string, j: string) => {
  try { const r = await db.query(`select public.${fn}($1, $2) r`, [u, j]); return { data: r.rows[0].r, error: null }; }
  catch (e: any) { return { data: null, error: { message: e.message } }; }
};
const derechos = (u: string, accion: string, j: string) =>
  derechosAlumno(u, { accion, jugador_id: j }, { claves, exportar: llamar('exportar_alumno_servidor'), suprimir: llamar('suprimir_alumno_servidor') });
const guardar = (u: string, p: any) => guardarInscripcion(u, p, { claves, hoy: new Date('2026-09-01T00:00:00Z'), exencionActiva: async () => false, rpc: rpcGuardar });


const tutor = (doc: string, over: any = {}) => ({ nombre: 'Tutor', apellidos: 'Ficticio', documento_numero: doc, relacion: 'MADRE', telefono_movil: '600000001',
  email: 't@ejemplo.test', es_firmante_principal: false, es_usuario_actual: false, ...over });
const payload = (over: any = {}) => ({
  organizacion_id: O.A, temporada: '2026-2027',
  alumno: { nombre: 'Alumno', apellidos: 'Ficticio', fecha_nacimiento: '2015-06-15', documento_tipo: 'DNI', documento_numero: '12345678Z', direccion: 'Calle Ficticia 1',
    codigo_postal: '28001', localidad: 'Ciudad', custodia_compartida: false, puede_irse_solo: false },
  deportivos: { nivel: 'INTERMEDIO', experiencia_anios: 2, experiencia_club: 'Club ficticio', modalidad: 'COLECTIVA' },
  franjas: [{ dia: 2, tramo: 'TARDE' }],
  tutores: [tutor('12345678Z', { es_firmante_principal: true, es_usuario_actual: true })],
  autorizados: [],
  salud: { emergencia_nombre: 'Contacto Ficticio', emergencia_telefono: '600000002', emergencia_parentesco: 'Abuela',
    alergias: { ninguna: false, texto: 'ALERGIA-SECRETA-PRUEBA' }, enfermedades: { ninguna: false, texto: 'ENFERMEDAD-SECRETA-PRUEBA' },
    medicacion: 'MEDICACION-SECRETA-PRUEBA', lesiones: 'LESION-SECRETA-PRUEBA', tiene_certificado_medico: true, certificado_fecha: '2026-08-01',
    tarjeta_sanitaria_o_seguro: 'TARJETA-SECRETA-PRUEBA', declaracion_aptitud: true },
  pago: { periodicidad: 'MENSUAL', forma_pago: 'DOMICILIACION', titular_cuenta: 'Titular Ficticio', iban: 'ES91 2100 0418 4502 0005 1332', mandato_sepa_aceptado: true },
  licencia: { tramita_licencia: false, seguro: 'INCLUIDO_POR_ESCUELA' },
  consentimientos: ['TRATAMIENTO_DATOS', 'DATOS_SALUD', 'REGLAMENTO_CONDICIONES'].map((tipo) => ({ tipo, aceptado: true, texto_version: 1 })),
  ...over,
});


const SECRETOS = ['ALERGIA-SECRETA-PRUEBA', 'ENFERMEDAD-SECRETA-PRUEBA', 'MEDICACION-SECRETA-PRUEBA', 'LESION-SECRETA-PRUEBA',
  'TARJETA-SECRETA-PRUEBA', 'Contacto Ficticio', 'Calle Ficticia', 'Titular Ficticio', '12345678Z', '87654321X', 'ES91', 'ES9121', 'Ficticio', 'Club ficticio'];
const TABLAS = ['jugador', 'alumno_ficha', 'tutor_legal', 'tutor_legal_jugador', 'persona_autorizada', 'inscripcion_escuela',
  'inscripcion_franja', 'inscripcion_salud', 'inscripcion_pago', 'consentimiento', 'borrador_inscripcion', 'tutor_jugador'];
const volcado = async () => {
  let t = '';
  for (const x of TABLAS) t += JSON.stringify(await sup(`select to_jsonb(t) r from ${x} t`));
  return t;
};

let J: string;
before(async () => {
  db = await nuevaBD();
  const users = Object.values(U).map((u, i) => `('${u}', 'u${i}@x.test')`).join(',');
  await db.exec(`
    insert into auth.users(id, email) values ${users};
    insert into organizacion(id, tipo, nombre) values ('${O.A}','ESCUELA','Escuela A'), ('${O.B}','ESCUELA','Escuela B');
    insert into asignacion_rol(usuario_id, rol_id, organizacion_id)
      select v.u::uuid, r.id, v.o::uuid from (values
        ('${U.admA}','ADMIN_ESCUELAS','${O.A}'), ('${U.admB}','ADMIN_ESCUELAS','${O.B}'),
        ('${U.tutA}','TUTOR','${O.A}'), ('${U.tutA2}','TUTOR','${O.A}'), ('${U.tutB}','TUTOR','${O.B}'), ('${U.entA}','ENTRENADOR','${O.A}')
      ) v(u, c, o) join rol r on r.codigo = v.c;
    insert into texto_legal_version(organizacion_id, tipo, version, contenido)
      select '${O.A}', t, 1, '[PLACEHOLDER]' from unnest(array['TRATAMIENTO_DATOS','DATOS_SALUD','REGLAMENTO_CONDICIONES','SALIDA_RECOGIDA']) t;
  `);
  const r = await guardar(U.tutA, payload({ autorizados: [{ nombre: 'Autorizada', apellidos: 'Ficticio', telefono: '600000009', parentesco: 'Tía' }],
    consentimientos: ['TRATAMIENTO_DATOS', 'DATOS_SALUD', 'REGLAMENTO_CONDICIONES', 'SALIDA_RECOGIDA'].map((tipo) => ({ tipo, aceptado: true, texto_version: 1 })) }));
  assert.equal(r.status, 200, JSON.stringify(r.body));
  I = r.body.inscripcion_id;
  J = (await sup(`select jugador_id j from inscripcion_escuela where id = $1`, [I]))[0].j;
});

test('exportar: el tutor obtiene todo lo guardado, con salud e IBAN descifrados, y queda registrado', async () => {
  const r = await derechos(U.tutA, 'EXPORTAR', J);
  assert.equal(r.status, 200, JSON.stringify(r.body));
  assert.equal(r.body.formato, 'ligaria-exportacion-alumno/1');
  const i = r.body.inscripciones[0];
  assert.equal(i.datos.salud.medicacion, 'MEDICACION-SECRETA-PRUEBA');
  assert.equal(i.datos.pago.iban, 'ES9121000418450200051332');
  assert.equal(i.datos.alumno.documento_numero, '12345678Z');
  assert.equal(i.datos.autorizados.length, 1);
  assert.equal(i.historial_consentimientos.length, 4);
  assert.match(i.mandato_referencia, /^MND-/);
  const log = await sup(`select usuario_id, accion from registro_acceso where recurso = 'exportacion' and recurso_id = $1`, [J]);
  assert.deepEqual(log, [{ usuario_id: U.tutA, accion: 'EXPORTAR' }]);
  assert.ok(!JSON.stringify(log).includes('SECRETA'), 'el registro no guarda contenido');
});

test('exportar: administración de la escuela sí; otra familia, otra escuela y entrenador no (403 indistinguible)', async () => {
  assert.equal((await derechos(U.admA, 'EXPORTAR', J)).status, 200);
  for (const u of [U.tutA2, U.tutB, U.admB, U.entA]) {
    const r = await derechos(u, 'EXPORTAR', J);
    assert.deepEqual([r.status, r.body], [403, { error: 'SIN_PERMISO' }], u);
  }
  assert.equal((await derechos(U.admA, 'EXPORTAR', id(999))).status, 403);
});

test('entrada inválida: 400 sin eco de datos', async () => {
  for (const e of [null, {}, { accion: 'BORRAR', jugador_id: J }, { accion: 'EXPORTAR', jugador_id: 'x' }]) {
    const r = await derechosAlumno(U.tutA, e, { claves, exportar: llamar('exportar_alumno_servidor'), suprimir: llamar('suprimir_alumno_servidor') });
    assert.deepEqual([r.status, r.body], [400, { error: 'PAYLOAD_INVALIDO' }]);
  }
});

test('suprimir: solo la administración de su escuela (el tutor la solicita; otra escuela no)', async () => {
  for (const u of [U.tutA, U.tutB, U.admB, U.entA]) assert.equal((await derechos(u, 'SUPRIMIR', J)).status, 403, u);
  assert.equal((await sup(`select count(*)::int n from jugador`))[0].n, 1, 'no se ha tocado nada');
});

test('suprimir dentro del plazo de conservación: ANONIMIZA y no queda ningún dato personal, salud ni IBAN', async () => {
  const r = await derechos(U.admA, 'SUPRIMIR', J);
  assert.deepEqual([r.status, r.body], [200, { modo: 'ANONIMIZADO' }]);
  const v = await volcado();
  for (const s of SECRETOS) assert.ok(!v.includes(s), `queda «${s}»`);
  assert.equal((await sup(`select count(*)::int n from inscripcion_salud`))[0].n, 0);
  const pago = (await sup(`select iban_cifrado, titular_cuenta, mandato_referencia, anonimizada, forma_pago from inscripcion_pago`))[0];
  assert.deepEqual(pago, { iban_cifrado: null, titular_cuenta: null, mandato_referencia: null, anonimizada: true, forma_pago: 'DOMICILIACION' });
  assert.equal((await sup(`select estado from inscripcion_escuela`))[0].estado, 'BAJA');
  assert.equal((await sup(`select count(*)::int n from consentimiento`))[0].n, 4, 'los consentimientos se conservan como prueba');
  assert.deepEqual((await sup(`select recurso, accion from registro_acceso where recurso = 'supresion'`)), [{ recurso: 'supresion', accion: 'SUPRIMIR' }]);
  // el tutor ya no accede al alumno anonimizado
  assert.equal((await derechos(U.tutA, 'EXPORTAR', J)).status, 403);
});

test('suprimir fuera del plazo de conservación: ELIMINA todo', async () => {
  await sup(`insert into config_escuela(organizacion_id, retencion_anios) values ($1, 0)`, [O.A]);
  const g = await guardar(U.tutA2, payload({
    alumno: { ...payload().alumno, nombre: 'Alumno', apellidos: 'Ficticio', documento_numero: '87654321X' },
    tutores: [tutor('87654321X', { es_firmante_principal: true, es_usuario_actual: true })] }));
  assert.equal(g.status, 200, JSON.stringify(g.body));
  const J2 = (await sup(`select jugador_id j from inscripcion_escuela where id = $1`, [g.body.inscripcion_id]))[0].j;
  const r = await derechos(U.admA, 'SUPRIMIR', J2);
  assert.deepEqual([r.status, r.body], [200, { modo: 'ELIMINADO' }]);
  assert.equal((await sup(`select count(*)::int n from jugador where id = $1`, [J2]))[0].n, 0);
  assert.equal((await sup(`select count(*)::int n from tutor_legal where upper(documento_numero) = '87654321X'`))[0].n, 0);
  assert.equal((await sup(`select count(*)::int n from inscripcion_escuela where jugador_id = $1`, [J2]))[0].n, 0);
  assert.equal((await sup(`select count(*)::int n from registro_acceso where recurso = 'supresion'`))[0].n, 2);
});

test('suprimir: un alumno con partidos se ANONIMIZA aunque haya vencido el plazo (la FK impide borrarlo)', async () => {
  const g = await guardar(U.tutA2, payload({
    alumno: { ...payload().alumno, documento_numero: '11111111H' },
    tutores: [tutor('11111111H', { es_firmante_principal: true, es_usuario_actual: true })],
    autorizados: [], consentimientos: ['TRATAMIENTO_DATOS', 'DATOS_SALUD', 'REGLAMENTO_CONDICIONES'].map((tipo) => ({ tipo, aceptado: true, texto_version: 1 })) }));
  assert.equal(g.status, 200, JSON.stringify(g.body));
  const J3 = (await sup(`select jugador_id j from inscripcion_escuela where id = $1`, [g.body.inscripcion_id]))[0].j;
  // Fila de partido sin cadena completa de competición: se omiten las FK solo para montar el caso.
  await db.exec(`set session_replication_role = replica;
    insert into partido_jugador(partido_id, jugador_id, lado) values ('${id(777)}', '${J3}', 'LOCAL');
    set session_replication_role = origin;`);
  const r = await derechos(U.admA, 'SUPRIMIR', J3);
  assert.deepEqual([r.status, r.body], [200, { modo: 'ANONIMIZADO' }]);
  assert.equal((await sup(`select nombre, apellidos, fecha_nacimiento from jugador where id = $1`, [J3]))[0].apellidos, 'Suprimido');
  assert.equal((await sup(`select count(*)::int n from inscripcion_salud`))[0].n, 0);
});

test('logs: exportar y suprimir no escriben datos personales ni de salud en consola (ni en errores)', async () => {
  const salida: string[] = [];
  const orig = { log: console.log, info: console.info, warn: console.warn, error: console.error, debug: console.debug };
  for (const k of Object.keys(orig)) (console as any)[k] = (...a: any[]) => salida.push(a.map(String).join(' '));
  try {
    await derechos(U.admA, 'EXPORTAR', J);
    await derechos(U.tutB, 'EXPORTAR', J);
    await derechos(U.tutB, 'SUPRIMIR', J);
    await derechosAlumno(U.admA, { accion: 'EXPORTAR', jugador_id: J }, { claves, exportar: async () => ({ data: { jugador_id: J, inscripciones: [{ salud_b64: 'basura', salud_key_version: 1 }] }, error: null }), suprimir: llamar('suprimir_alumno_servidor') });
  } finally { Object.assign(console, orig); }
  for (const s of ['ALERGIA-SECRETA-PRUEBA', 'MEDICACION', 'Ficticio', 'ES91', '12345678Z']) assert.ok(!salida.join('\n').includes(s), s);
});
