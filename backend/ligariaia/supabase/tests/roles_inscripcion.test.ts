// Roles y permisos de la inscripción, de extremo a extremo: Edge Function de guardado (validar + cifrar) → RPC en
// PGlite → Edge Function de lectura (filtrado en servidor). Solo datos ficticios.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { nuevaBD, como } from './harness.js';
import { guardarInscripcion } from '../functions/guardar-inscripcion/guardar.ts';
import { leerInscripcion } from '../functions/leer-inscripcion/leer.ts';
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
const rpcLeer = async (u: string, i: string) => {
  try { const r = await db.query('select public.leer_inscripcion_servidor($1, $2) r', [u, i]); return { data: r.rows[0].r, error: null }; }
  catch (e: any) { return { data: null, error: { message: e.message } }; }
};
const guardar = (u: string, p: any) => guardarInscripcion(u, p, { claves, hoy: new Date('2026-09-01T00:00:00Z'), exencionActiva: async () => false, rpc: rpcGuardar });
const leer = (u: string, i: string) => leerInscripcion(u, { inscripcion_id: i }, { claves, rpc: rpcLeer });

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

before(async () => {
  db = await nuevaBD();
  const users = Object.values(U).map((u, i) => `('${u}', 'u${i}@x.test')`).join(',');
  await db.exec(`
    insert into auth.users(id, email) values ${users};
    insert into organizacion(id, tipo, nombre) values ('${O.A}','ESCUELA','Escuela A'), ('${O.B}','ESCUELA','Escuela B');
    insert into asignacion_rol(usuario_id, rol_id, organizacion_id)
      select v.u::uuid, r.id, v.o::uuid from (values
        ('${U.admA}','ADMIN_ESCUELAS','${O.A}'), ('${U.admB}','ADMIN_ESCUELAS','${O.B}'), ('${U.sup}','ADMINISTRADOR',null),
        ('${U.tutA}','TUTOR','${O.A}'), ('${U.tutA2}','TUTOR','${O.A}'), ('${U.tutB}','TUTOR','${O.B}'),
        ('${U.entA}','ENTRENADOR','${O.A}'), ('${U.entA2}','ENTRENADOR','${O.A}'), ('${U.entB}','ENTRENADOR','${O.B}')
      ) v(u, c, o) join rol r on r.codigo = v.c;
    insert into equipo(id, organizacion_id, nombre, deporte) values
      ('${EQ.g1}','${O.A}','Grupo 1','TENIS'), ('${EQ.g2}','${O.A}','Grupo 2','TENIS'), ('${EQ.gB}','${O.B}','Grupo B','TENIS');
    insert into entrenador_equipo(equipo_id, usuario_id) values ('${EQ.g1}','${U.entA}'), ('${EQ.g2}','${U.entA2}'), ('${EQ.gB}','${U.entB}');
    insert into texto_legal_version(organizacion_id, tipo, version, contenido)
      select '${O.A}', t, 1, '[PLACEHOLDER]' from unnest(array['TRATAMIENTO_DATOS','DATOS_SALUD','REGLAMENTO_CONDICIONES']) t;
  `);
  const r = await guardar(U.tutA, payload());
  assert.equal(r.status, 200);
  I = r.body.inscripcion_id;
});

test('tutor: lee su inscripción completa (salud e IBAN descifrados) para poder editarla', async () => {
  const r = await leer(U.tutA, I);
  assert.equal(r.status, 200);
  assert.equal(r.body.perfil, 'COMPLETO');
  const d = r.body.datos;
  assert.equal(d.salud.alergias.texto, 'ALERGIA-SECRETA-PRUEBA');
  assert.equal(d.salud.medicacion, 'MEDICACION-SECRETA-PRUEBA');
  assert.equal(d.pago.iban, 'ES9121000418450200051332');
  assert.equal(d.alumno.nombre, 'Alumno');
  assert.equal(d.deportivos.nivel, 'INTERMEDIO');
  assert.equal(d.tutores[0].es_usuario_actual, true);
  assert.equal(d.tutores[0].es_firmante_principal, true);
  assert.equal(d.consentimientos.length, 3);
});

test('tutor: lo leído se puede volver a guardar tal cual (ida y vuelta) y la edición no duplica nada', async () => {
  const d = (await leer(U.tutA, I)).body.datos;
  d.deportivos.nivel = 'AVANZADO';
  const r = await guardar(U.tutA, { ...d, jugador_id: d.jugador_id });
  assert.equal(r.status, 200, JSON.stringify(r.body));
  assert.equal(r.body.inscripcion_id, I);
  assert.equal((await leer(U.tutA, I)).body.datos.deportivos.nivel, 'AVANZADO');
  assert.equal((await sup(`select count(*)::int n from inscripcion_escuela`))[0].n, 1);
});

test('tutor: no accede a inscripciones ajenas (otra familia, otra escuela) ni a ids que no existen', async () => {
  for (const u of [U.tutA2, U.tutB]) {
    const r = await leer(u, I);
    assert.deepEqual([r.status, r.body], [403, { error: 'SIN_PERMISO' }]);
  }
  assert.equal((await leer(U.tutA, id(999))).status, 403);
  assert.equal((await leer(U.tutA, 'no-es-uuid')).status, 400);
  // tampoco puede editarla
  const d = (await leer(U.tutA, I)).body.datos;
  assert.equal((await guardar(U.tutA2, { ...d, jugador_id: d.jugador_id })).status, 403);
  assert.equal((await guardar(U.tutB, { ...d, jugador_id: d.jugador_id })).status, 403);
});

test('tutor: la lista (vista) muestra solo sus inscripciones y no puede cambiar el estado ni el grupo', async () => {
  const mias = (u: string) => como(db, u, (c: any) => c(`select id from v_mis_inscripciones`)).then((r: any) => r.rows);
  assert.equal((await mias(U.tutA)).length, 1);
  assert.equal((await mias(U.tutA2)).length, 0);
  assert.equal((await mias(U.tutB)).length, 0);
  assert.equal((await mias(U.admA)).length, 1);
  assert.equal((await mias(U.admB)).length, 0);
  assert.equal((await mias(U.entA)).length, 0, 'el entrenador no lista inscripciones por la vista');
  const upd = await como(db, U.tutA, (c: any) => c(`update inscripcion_escuela set estado = 'ACTIVA', grupo_equipo_id = '${EQ.g1}' where id = '${I}'`));
  assert.equal(upd.affectedRows, 0, 'el tutor no puede modificar campos de administración');
});

test('administración: ve todas las de su escuela y no las de otra; gestiona estado y grupo', async () => {
  assert.equal((await leer(U.admA, I)).body.perfil, 'COMPLETO');
  assert.equal((await leer(U.admB, I)).status, 403);
  assert.equal((await leer(U.sup, I)).body.perfil, 'COMPLETO'); // superadministrador de la plataforma
  const upd = await como(db, U.admA, (c: any) => c(`update inscripcion_escuela set estado = 'ACTIVA', grupo_equipo_id = '${EQ.g1}' where id = '${I}'`));
  assert.equal(upd.affectedRows, 1);
  const otra = await como(db, U.admB, (c: any) => c(`update inscripcion_escuela set estado = 'BAJA' where id = '${I}'`));
  assert.equal(otra.affectedRows, 0);
});

test('administración: el grupo y el entrenador deben ser de la misma escuela', async () => {
  await assert.rejects(() => como(db, U.admA, (c: any) => c(`update inscripcion_escuela set grupo_equipo_id = '${EQ.gB}' where id = '${I}'`)), /GRUPO_INVALIDO/);
  await assert.rejects(() => como(db, U.admA, (c: any) => c(`update inscripcion_escuela set entrenador_usuario_id = '${U.entB}' where id = '${I}'`)), /ENTRENADOR_INVALIDO/);
});

test('entrenador: recibe SOLO nivel, grupo, alergias y contacto de emergencia (respuesta del servidor)', async () => {
  const r = await leer(U.entA, I);
  assert.equal(r.status, 200);
  assert.deepEqual(Object.keys(r.body).sort(), ['alergias', 'apellidos', 'contacto_emergencia', 'grupo', 'inscripcion_id', 'nivel', 'nombre', 'perfil']);
  assert.equal(r.body.perfil, 'ENTRENADOR');
  assert.equal(r.body.nivel, 'AVANZADO');
  assert.equal(r.body.grupo, 'Grupo 1');
  assert.equal(r.body.alergias.texto, 'ALERGIA-SECRETA-PRUEBA');
  assert.deepEqual(r.body.contacto_emergencia, { nombre: 'Contacto Ficticio', telefono: '600000002', parentesco: 'Abuela' });
  // nada más de la inscripción llega al cliente
  const texto = JSON.stringify(r.body);
  for (const prohibido of ['MEDICACION-SECRETA', 'LESION-SECRETA', 'ENFERMEDAD-SECRETA', 'TARJETA-SECRETA', 'ES91', 'Titular Ficticio', 'Calle Ficticia',
    '12345678Z', 't@ejemplo.test', '600000001', '2015-06-15', 'MENSUAL', 'DOMICILIACION', 'Club ficticio']) {
    assert.ok(!texto.includes(prohibido), prohibido);
  }
});

test('entrenador: solo los alumnos de sus grupos; otro grupo, otra escuela o baja → sin acceso', async () => {
  for (const u of [U.entA2, U.entB]) assert.deepEqual([(await leer(u, I)).status, (await leer(u, I)).body], [403, { error: 'SIN_PERMISO' }]);
  const lista = (u: string) => como(db, u, (c: any) => c(`select * from mis_alumnos_entrenador()`)).then((r: any) => r.rows);
  const mia = await lista(U.entA);
  assert.equal(mia.length, 1);
  assert.deepEqual(Object.keys(mia[0]).sort(), ['apellidos', 'grupo', 'inscripcion_id', 'nivel', 'nombre']);
  assert.equal((await lista(U.entA2)).length, 0);
  assert.equal((await lista(U.entB)).length, 0);
  await sup(`update inscripcion_escuela set estado = 'BAJA' where id = '${I}'`);
  assert.equal((await leer(U.entA, I)).status, 403);
  assert.equal((await lista(U.entA)).length, 0);
  await sup(`update inscripcion_escuela set estado = 'ACTIVA' where id = '${I}'`);
});

test('entrenador: no accede a ninguna tabla de inscripción ni a las RPC de servicio', async () => {
  for (const t of ['inscripcion_escuela', 'alumno_ficha', 'tutor_legal', 'persona_autorizada', 'consentimiento', 'inscripcion_franja']) {
    assert.equal((await como(db, U.entA, (c: any) => c(`select 1 from ${t}`))).rows.length, 0, t);
  }
  for (const t of ['inscripcion_salud', 'inscripcion_pago']) await assert.rejects(() => como(db, U.entA, (c: any) => c(`select 1 from ${t}`)), /permission denied/);
  await assert.rejects(() => como(db, U.entA, (c: any) => c(`select public.leer_inscripcion_servidor('${U.entA}', '${I}')`)), /permission denied/);
});

test('un usuario con dos roles (entrenador y tutor del alumno) recibe la vista completa como tutor', async () => {
  await sup(`insert into tutor_jugador(tutor_usuario_id, jugador_id) select '${U.entA}', jugador_id from inscripcion_escuela where id = '${I}'`);
  assert.equal((await leer(U.entA, I)).body.perfil, 'COMPLETO');
  await sup(`delete from tutor_jugador where tutor_usuario_id = '${U.entA}'`);
});

test('registro de accesos: cada lectura queda anotada (quién, qué, cuándo) sin contenido', async () => {
  const filas = await sup(`select usuario_id, recurso, accion, ocurrido_en is not null f from registro_acceso where accion = 'LEER' order by id`);
  assert.ok(filas.length >= 5);
  assert.ok(filas.every((f: any) => f.f));
  const delTutor = filas.filter((f: any) => f.usuario_id === U.tutA).map((f: any) => f.recurso).sort();
  assert.ok(delTutor.includes('inscripcion_salud') && delTutor.includes('inscripcion_pago') && delTutor.includes('inscripcion_escuela'));
  // como entrenador solo lee salud; pago e inscripción solo constan una vez (la lectura como tutor del test anterior)
  const delEntrenador = filas.filter((f: any) => f.usuario_id === U.entA).map((f: any) => f.recurso);
  assert.equal(delEntrenador.filter((r: string) => r === 'inscripcion_pago').length, 1);
  assert.equal(delEntrenador.filter((r: string) => r === 'inscripcion_escuela').length, 1);
  assert.ok(delEntrenador.filter((r: string) => r === 'inscripcion_salud').length >= 2);
  // los accesos denegados no registran lecturas
  assert.equal(filas.filter((f: any) => f.usuario_id === U.tutB || f.usuario_id === U.entB).length, 0);
  // y la tabla no guarda contenido: solo estas columnas
  const cols = (await sup(`select column_name from information_schema.columns where table_name = 'registro_acceso' order by 1`)).map((c: any) => c.column_name);
  assert.deepEqual(cols, ['accion', 'id', 'ocurrido_en', 'recurso', 'recurso_id', 'usuario_id']);
});

test('errores de lectura: genéricos, sin datos; un bloque cifrado corrupto no se devuelve', async () => {
  const roto = await leerInscripcion(U.tutA, { inscripcion_id: I }, { claves, rpc: async () => ({ data: null, error: { message: 'fallo (12345678Z)' } }) });
  assert.deepEqual([roto.status, roto.body], [500, { error: 'ERROR_INTERNO' }]);
  const corrupto = await leerInscripcion(U.tutA, { inscripcion_id: I }, { claves, rpc: async () => ({
    data: { perfil: 'ENTRENADOR', salud_b64: Buffer.from('basura-no-cifrada-1234567890').toString('base64'), salud_key_version: 1 }, error: null }) });
  assert.deepEqual([corrupto.status, corrupto.body], [500, { error: 'ERROR_INTERNO' }]);
});

test('logs: leer inscripciones no escribe datos personales ni de salud en consola', async () => {
  const salida: string[] = [];
  const orig = { log: console.log, info: console.info, warn: console.warn, error: console.error, debug: console.debug };
  for (const k of Object.keys(orig)) (console as any)[k] = (...a: any[]) => salida.push(a.map(String).join(' '));
  try { await leer(U.tutA, I); await leer(U.entA, I); await leer(U.tutB, I); } finally { Object.assign(console, orig); }
  for (const s of ['ALERGIA-SECRETA-PRUEBA', 'MEDICACION', 'Ficticio', 'ES91']) assert.ok(!salida.join('\n').includes(s), s);
});
