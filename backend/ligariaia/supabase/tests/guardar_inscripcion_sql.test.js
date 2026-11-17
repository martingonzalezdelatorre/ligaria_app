// RPC transaccional public.guardar_inscripcion_servidor (0006): permisos, reglas de BD y consentimientos. Datos ficticios.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { nuevaBD, como } from './harness.js';

const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const U = { adm: id(1), admB: id(2), tutA: id(3), tutA2: id(4), sinRol: id(5), tutB: id(6) };
const O = { A: id(101), B: id(102) };
let db;
const q = (sql, p) => db.query(sql, p).then((r) => r.rows);
const guardar = (usuario, payload) => db.query('select public.guardar_inscripcion_servidor($1, $2::jsonb) r', [usuario, JSON.stringify(payload)]).then((r) => r.rows[0].r);

const tutor = (doc, over = {}) => ({
  nombre: 'Tutor', apellidos: 'Ficticio', documento_numero: doc, relacion: 'MADRE', telefono_movil: '600000001',
  email: 't@ejemplo.test', es_firmante_principal: false, es_usuario_actual: false, ...over,
});
const base = (over = {}) => ({
  organizacion_id: O.A, temporada: '2026-2027',
  alumno: { nombre: 'Alumno', apellidos: 'Ficticio', fecha_nacimiento: '2015-06-15', puede_irse_solo: false, custodia_compartida: false },
  deportivos: { nivel: 'INICIACION', modalidad: 'COLECTIVA', mano_dominante: 'ZURDO' },
  franjas: [{ dia: 2, tramo: 'TARDE' }, { dia: 4, tramo: 'MANANA' }],
  tutores: [tutor('00000001R', { es_firmante_principal: true, es_usuario_actual: true })],
  autorizados: [],
  salud: { datos_cifrados: Buffer.from('bytes-cifrados-ficticios').toString('base64'), key_version: 1 },
  pago: { periodicidad: 'MENSUAL', forma_pago: 'TRANSFERENCIA' },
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
        ('${U.adm}','ADMIN_ESCUELAS','${O.A}'), ('${U.admB}','ADMIN_ESCUELAS','${O.B}'),
        ('${U.tutA}','TUTOR','${O.A}'), ('${U.tutA2}','TUTOR','${O.A}'), ('${U.tutB}','TUTOR','${O.B}')
      ) v(u, c, o) join rol r on r.codigo = v.c;
    insert into texto_legal_version(organizacion_id, tipo, version, contenido)
      select '${O.A}', t, v, '[PLACEHOLDER ' || t || ']' from unnest(array['TRATAMIENTO_DATOS','DATOS_SALUD','REGLAMENTO_CONDICIONES','SALIDA_RECOGIDA','EXENCION_RESPONSABILIDAD']) t, generate_series(1, 2) v;
  `);
});

let jA, iA;

test('un tutor crea un alumno nuevo: queda todo guardado, enlazado y legible solo por él', async () => {
  const r = await guardar(U.tutA, base());
  jA = r.jugador_id; iA = r.inscripcion_id;
  assert.ok(jA && iA);
  assert.equal((await q(`select count(*)::int n from inscripcion_franja where inscripcion_id = '${iA}'`))[0].n, 2);
  const ie = (await q(`select estado, nivel, firmante_tutor_id from inscripcion_escuela where id = '${iA}'`))[0];
  assert.equal(ie.estado, 'PENDIENTE');
  assert.equal((await q(`select mano_dominante m from jugador where id = '${jA}'`))[0].m, 'ZURDO');
  // salud guardada como bytes cifrados, tal cual los entregó la Edge Function
  assert.equal((await q(`select convert_from(datos_cifrados, 'UTF8') t from inscripcion_salud where inscripcion_id = '${iA}'`))[0].t, 'bytes-cifrados-ficticios');
  assert.equal((await q(`select count(*)::int n from tutor_jugador where jugador_id = '${jA}' and tutor_usuario_id = '${U.tutA}'`))[0].n, 1);
  assert.equal((await como(db, U.tutA, (c) => c(`select 1 from inscripcion_escuela`))).rows.length, 1);
  assert.equal((await como(db, U.tutA2, (c) => c(`select 1 from inscripcion_escuela`))).rows.length, 0);
});

test('consentimientos: se guardan con usuario, versión y fecha; el registro de accesos no lleva contenido', async () => {
  const c = await q(`select tipo, aceptado, texto_version, usuario_id, otorgado_en is not null f from consentimiento where inscripcion_id = '${iA}' order by tipo`);
  assert.equal(c.length, 3);
  assert.ok(c.every((x) => x.aceptado && x.texto_version === 1 && x.usuario_id === U.tutA && x.f));
  const log = await q(`select recurso, accion, usuario_id from registro_acceso where recurso_id = '${iA}'`);
  assert.equal(log.length, 3);
  assert.ok(log.every((l) => l.accion === 'CREAR' && l.usuario_id === U.tutA));
});

test('consentimientos obligatorios y texto versionado inexistente', async () => {
  for (const t of ['TRATAMIENTO_DATOS', 'DATOS_SALUD', 'REGLAMENTO_CONDICIONES']) {
    await assert.rejects(() => guardar(U.tutA, base({ tutores: [tutor('00000009R', { es_firmante_principal: true, es_usuario_actual: true })],
      consentimientos: base().consentimientos.filter((c) => c.tipo !== t) })), /CONSENTIMIENTO_OBLIGATORIO/);
  }
  const rech = base().consentimientos.map((c) => (c.tipo === 'DATOS_SALUD' ? { ...c, aceptado: false } : c));
  await assert.rejects(() => guardar(U.tutA, base({ consentimientos: rech })), /CONSENTIMIENTO_OBLIGATORIO/);
  const v9 = base().consentimientos.map((c) => ({ ...c, texto_version: 9 }));
  await assert.rejects(() => guardar(U.tutA, base({ consentimientos: v9 })), /TEXTO_NO_VIGENTE/);
  // salida/recogida obligatoria si hay autorizados
  await assert.rejects(() => guardar(U.tutA, base({ autorizados: [{ nombre: 'A', apellidos: 'B', telefono: '600000003', parentesco: 'Tío' }] })), /CONSENTIMIENTO_OBLIGATORIO/);
  assert.equal((await q(`select count(*)::int n from jugador`))[0].n, 1, 'los rechazos no dejan filas a medias');
});

test('reguardar: edita sin duplicar; el consentimiento solo añade fila si cambia', async () => {
  const p = base({ jugador_id: jA, deportivos: { nivel: 'AVANZADO', modalidad: 'OTRA', modalidad_otra: 'Pádel' } });
  const r = await guardar(U.tutA, p);
  assert.equal(r.inscripcion_id, iA);
  assert.equal((await q(`select nivel from inscripcion_escuela where id = '${iA}'`))[0].nivel, 'AVANZADO');
  assert.equal((await q(`select count(*)::int n from consentimiento where inscripcion_id = '${iA}'`))[0].n, 3);
  const nuevos = [...p.consentimientos, { tipo: 'DATOS_SALUD', aceptado: true, texto_version: 2 }].reduce((m, c) => m.set(c.tipo, c), new Map());
  await guardar(U.tutA, { ...p, consentimientos: [...nuevos.values()] });
  assert.equal((await q(`select count(*)::int n from consentimiento where inscripcion_id = '${iA}'`))[0].n, 4);
  assert.equal((await q(`select count(*)::int n from registro_acceso where recurso_id = '${iA}' and accion = 'EDITAR'`))[0].n, 6);
});

test('permisos: sin rol de tutor, otra familia, otra escuela o alumno inexistente → SIN_PERMISO', async () => {
  await assert.rejects(() => guardar(U.sinRol, base()), /SIN_PERMISO/);
  await assert.rejects(() => guardar(U.tutA2, base({ jugador_id: jA })), /SIN_PERMISO/);
  await assert.rejects(() => guardar(U.tutB, base({ jugador_id: jA, organizacion_id: O.B })), /SIN_PERMISO/);
  await assert.rejects(() => guardar(U.admB, base({ jugador_id: jA })), /SIN_PERMISO/);
  await assert.rejects(() => guardar(U.tutA, base({ jugador_id: id(999) })), /SIN_PERMISO/);
  assert.equal((await guardar(U.adm, base({ jugador_id: jA }))).jugador_id, jA); // la administración sí
});

test('reglas de BD: 1-2 tutores, un único firmante, tutor actual requerido', async () => {
  const f = (d, o = {}) => tutor(d, { es_firmante_principal: true, ...o });
  await assert.rejects(() => guardar(U.adm, base({ tutores: [] })), /TUTORES_INVALIDOS/);
  await assert.rejects(() => guardar(U.adm, base({ tutores: [f('1R'), f('2W'), f('3A')] })), /TUTORES_INVALIDOS/);
  await assert.rejects(() => guardar(U.adm, base({ tutores: [f('00000011R'), f('00000012W')] })), /FIRMANTE_INVALIDO/);
  await assert.rejects(() => guardar(U.adm, base({ tutores: [tutor('00000011R')] })), /FIRMANTE_INVALIDO/);
  await assert.rejects(() => guardar(U.tutA2, base({ tutores: [f('00000013A')] })), /TUTOR_ACTUAL_REQUERIDO/);
});

test('un tutor ajeno no se puede enlazar (evita leer datos de otra familia) y el segundo tutor es opcional', async () => {
  // el DNI 00000001R ya es el tutor de la familia de tutA: tutA2 no puede reutilizarlo
  await assert.rejects(() => guardar(U.tutA2, base({ tutores: [tutor('00000001R', { es_firmante_principal: true, es_usuario_actual: true })] })), /TUTOR_EXISTENTE/);
  // con 2 tutores en la familia propia, sí; y se reutiliza el tutor entre hermanos
  const r2 = await guardar(U.tutA, base({ alumno: { nombre: 'Hermano', apellidos: 'Ficticio', fecha_nacimiento: '2017-01-01' },
    tutores: [tutor('00000001R', { es_firmante_principal: true, es_usuario_actual: true }), tutor('00000002W', { relacion: 'PADRE' })] }));
  assert.equal((await q(`select count(*)::int n from tutor_legal where upper(documento_numero) = '00000001R'`))[0].n, 1);
  assert.equal((await q(`select count(*)::int n from tutor_legal_jugador where jugador_id = '${r2.jugador_id}'`))[0].n, 2);
});

test('domiciliación: IBAN cifrado + referencia de mandato generada; sin domiciliación el IBAN se rechaza', async () => {
  const iban = Buffer.from('iban-cifrado-ficticio').toString('base64');
  const pago = { periodicidad: 'TRIMESTRAL', forma_pago: 'DOMICILIACION', titular_cuenta: 'Titular Ficticio', iban_cifrado: iban, key_version: 1, mandato_sepa_aceptado: true };
  await guardar(U.tutA, base({ jugador_id: jA, pago }));
  const p = (await q(`select mandato_referencia ref, mandato_fecha is not null f, convert_from(iban_cifrado,'UTF8') c from inscripcion_pago where inscripcion_id = '${iA}'`))[0];
  assert.match(p.ref, /^MND-[0-9A-F]{12}$/);
  assert.ok(p.f);
  assert.equal(p.c, 'iban-cifrado-ficticio');
  const ref1 = p.ref;
  await guardar(U.tutA, base({ jugador_id: jA, pago }));
  assert.equal((await q(`select mandato_referencia r from inscripcion_pago where inscripcion_id = '${iA}'`))[0].r, ref1, 'la referencia del mandato es estable');
  await assert.rejects(() => guardar(U.tutA, base({ jugador_id: jA, pago: { ...pago, forma_pago: 'TRANSFERENCIA' } })), /check/i);
});

test('inscripción en baja: el tutor no puede reabrirla; la administración sí', async () => {
  await db.exec(`update inscripcion_escuela set estado = 'BAJA' where id = '${iA}'`);
  await assert.rejects(() => guardar(U.tutA, base({ jugador_id: jA })), /INSCRIPCION_EN_BAJA/);
  await guardar(U.adm, base({ jugador_id: jA }));
});

test('borrador: se elimina al enviar (solo el del propio usuario)', async () => {
  await db.exec(`update inscripcion_escuela set estado = 'ACTIVA' where id = '${iA}'`);
  await db.exec(`insert into borrador_inscripcion(id, usuario_id, organizacion_id, payload_cifrado, key_version, expira_en) values
    ('${id(701)}','${U.tutA}','${O.A}','\\x00',1, now() + interval '1 day'), ('${id(702)}','${U.tutA2}','${O.A}','\\x00',1, now() + interval '1 day')`);
  await guardar(U.tutA, base({ jugador_id: jA, borrador_id: id(702) })); // ajeno: no se borra
  assert.equal((await q(`select count(*)::int n from borrador_inscripcion`))[0].n, 2);
  await guardar(U.tutA, base({ jugador_id: jA, borrador_id: id(701) }));
  assert.equal((await q(`select count(*)::int n from borrador_inscripcion`))[0].n, 1);
});

test('la RPC solo es invocable por service_role (no por usuarios de la API)', async () => {
  await assert.rejects(() => como(db, U.tutA, (c) => c(`select public.guardar_inscripcion_servidor('${U.tutA}', '{}'::jsonb)`)), /permission denied/);
});
