// Guardado de la inscripción en servidor (Edge Function): validación, cifrado y privacidad. Datos ficticios.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { guardarInscripcion } from '../functions/guardar-inscripcion/guardar.ts';
import { clavesDeEntorno, cifrar, descifrar } from '../functions/guardar-inscripcion/cifrado.ts';
import { validarDniNie, validarIban, validarTelefono, validarEmail, edadEn } from '../functions/guardar-inscripcion/formatos.ts';

const b64 = (n: number) => Buffer.from(crypto.getRandomValues(new Uint8Array(n))).toString('base64');
const ENTORNO: Record<string, string> = { INSCRIPCION_CLAVE_ACTUAL: '2', INSCRIPCION_CLAVE_V1: b64(32), INSCRIPCION_CLAVE_V2: b64(32) };
const claves = clavesDeEntorno((k) => ENTORNO[k]);
const HOY = new Date('2026-09-01T00:00:00Z');
const USU = '00000000-0000-0000-0000-0000000000aa';

const tutor = (principal = false, doc = '12345678Z') => ({
  nombre: 'Tutor', apellidos: 'Ficticio', documento_numero: doc, relacion: 'MADRE', telefono_movil: '600000001',
  telefono_alternativo: '910000000', email: 'tutor@ejemplo.test', es_firmante_principal: principal, es_usuario_actual: principal,
});
const valido = (): any => ({
  organizacion_id: '00000000-0000-0000-0000-000000000101', temporada: '2026-2027',
  alumno: { nombre: 'Alumno', apellidos: 'Ficticio', fecha_nacimiento: '2015-06-15', documento_tipo: 'DNI', documento_numero: '12345678Z',
    direccion: 'Calle Ficticia 1', codigo_postal: '28001', localidad: 'Ciudad', custodia_compartida: false, puede_irse_solo: false },
  deportivos: { nivel: 'INICIACION', experiencia_anios: 1, experiencia_club: 'Club ficticio', modalidad: 'COLECTIVA' },
  franjas: [{ dia: 2, tramo: 'TARDE' }],
  tutores: [tutor(true), tutor(false, 'X1234567L')],
  autorizados: [],
  salud: { emergencia_nombre: 'Contacto', emergencia_telefono: '600000002', emergencia_parentesco: 'Abuela',
    alergias: { ninguna: false, texto: 'ALERGIA-SECRETA-PRUEBA' }, enfermedades: { ninguna: true }, medicacion: 'ninguna', lesiones: 'ninguna',
    tiene_certificado_medico: true, certificado_fecha: '2026-08-01', tarjeta_sanitaria_o_seguro: 'S-0001', declaracion_aptitud: true },
  pago: { periodicidad: 'MENSUAL', forma_pago: 'TRANSFERENCIA' },
  licencia: { tramita_licencia: false, seguro: 'INCLUIDO_POR_ESCUELA' },
  consentimientos: ['TRATAMIENTO_DATOS', 'DATOS_SALUD', 'REGLAMENTO_CONDICIONES', 'ATENCION_MEDICA_URGENCIA']
    .map((tipo) => ({ tipo, aceptado: true, texto_version: 1 })),
});

type Captura = { llamadas: any[] };
function deps(over: any = {}, cap: Captura = { llamadas: [] }) {
  return {
    cap,
    d: {
      claves, hoy: HOY, exencionActiva: async () => false,
      rpc: async (u: string, p: any) => { cap.llamadas.push({ u, p }); return { data: { inscripcion_id: 'i1', jugador_id: 'j1' }, error: null }; },
      ...over,
    },
  };
}
const guardar = (p: any, o: any = {}) => { const { d, cap } = deps(o); return guardarInscripcion(USU, p, d).then((r) => ({ r, cap })); };
const tiene = (r: any, campo: string, codigo: string) => (r.body.errores ?? []).some((e: any) => e.campo === campo && e.codigo === codigo);

test('una inscripción válida se guarda y devuelve solo avisos', async () => {
  const { r, cap } = await guardar(valido());
  assert.equal(r.status, 200);
  assert.equal(cap.llamadas.length, 1);
  assert.equal(r.body.inscripcion_id, 'i1');
});

test('obligatorios: payload vacío o tipos erróneos se rechazan sin llamar a la BD', async () => {
  for (const mal of [null, [], 'x', {}, { organizacion_id: 'o' }]) {
    const { r, cap } = await guardar(mal);
    assert.equal(r.status, 400);
    assert.equal(cap.llamadas.length, 0);
  }
  const { r, cap } = await guardar({ organizacion_id: 'o', temporada: '2026-2027' });
  assert.equal(r.status, 422);
  assert.equal(cap.llamadas.length, 0);
  for (const c of ['alumno.nombre', 'alumno.apellidos', 'alumno.fechaNacimiento', 'deportivos.nivel', 'deportivos.franjas',
    'deportivos.modalidad', 'salud.alergias', 'salud.enfermedades', 'pago.periodicidad', 'pago.formaPago', 'licencia.seguro']) {
    assert.ok(tiene(r, c, 'obligatorio'), c);
  }
});

test('condicionales: licencia, domiciliación, seguro propio, custodia compartida y modalidad «otra»', async () => {
  let p = valido(); p.licencia.tramita_licencia = true; p.alumno.documento_numero = ''; p.alumno.nacionalidad = '';
  let { r } = await guardar(p);
  assert.ok(tiene(r, 'alumno.documento', 'condicional') && tiene(r, 'alumno.nacionalidad', 'condicional'));

  p = valido(); p.pago.forma_pago = 'DOMICILIACION';
  ({ r } = await guardar(p));
  assert.ok(tiene(r, 'pago.titularCuenta', 'obligatorio') && tiene(r, 'pago.iban', 'obligatorio') && tiene(r, 'pago.mandatoSepa', 'obligatorio'));

  p = valido(); p.licencia.seguro = 'PROPIO';
  ({ r } = await guardar(p));
  assert.ok(tiene(r, 'licencia.aseguradora', 'condicional') && tiene(r, 'licencia.poliza', 'condicional'));

  p = valido(); p.tutores[0].restricciones_recogida = 'texto';
  ({ r } = await guardar(p));
  assert.ok(tiene(r, 'tutores[0].restriccionesRecogida', 'condicional'));
  p.alumno.custodia_compartida = true;
  assert.equal((await guardar(p)).r.status, 200);

  p = valido(); p.deportivos.modalidad = 'OTRA';
  ({ r } = await guardar(p));
  assert.ok(tiene(r, 'deportivos.modalidadOtra', 'condicional'));
});

test('formatos: DNI con letra incorrecta, IBAN con dígito de control incorrecto, teléfono y email', async () => {
  assert.equal(validarDniNie('12345678Z'), true);
  assert.equal(validarDniNie('12345678A'), false);
  assert.equal(validarIban('ES91 2100 0418 4502 0005 1332'), true);
  assert.equal(validarIban('ES92 2100 0418 4502 0005 1332'), false);
  assert.equal(validarTelefono('910000000', true), false);
  assert.equal(validarEmail('no-es-email'), false);
  const p = valido(); p.alumno.documento_numero = '12345678A'; p.tutores[0].email = 'mal'; p.tutores[0].telefono_movil = '123';
  p.pago = { periodicidad: 'MENSUAL', forma_pago: 'DOMICILIACION', titular_cuenta: 'T', iban: 'ES92 2100 0418 4502 0005 1332', mandato_sepa_aceptado: true };
  const { r } = await guardar(p);
  for (const c of ['alumno.documento', 'tutores[0].email', 'tutores[0].telefonoMovil', 'pago.iban']) assert.ok(tiene(r, c, 'formato'), c);
});

test('edad: borde exacto de 14 años', () => {
  const nac = new Date('2012-03-10T00:00:00Z');
  assert.equal(edadEn(nac, new Date('2026-03-09T00:00:00Z')), 13);
  assert.equal(edadEn(nac, new Date('2026-03-10T00:00:00Z')), 14);
});

test('consentimientos: no se envía sin los obligatorios; salida/recogida y exención condicionales', async () => {
  for (const t of ['TRATAMIENTO_DATOS', 'DATOS_SALUD', 'REGLAMENTO_CONDICIONES']) {
    const p = valido(); p.consentimientos = p.consentimientos.filter((c: any) => c.tipo !== t);
    const { r, cap } = await guardar(p);
    assert.equal(r.status, 422);
    assert.ok(tiene(r, `consentimientos.${t}`, 'consentimiento'));
    assert.equal(cap.llamadas.length, 0);
  }
  const p = valido(); p.consentimientos.find((c: any) => c.tipo === 'DATOS_SALUD').aceptado = false; // rechazado = no aceptado
  assert.equal((await guardar(p)).r.status, 422);
  const q = valido(); q.alumno.puede_irse_solo = true;
  assert.ok(tiene((await guardar(q)).r, 'consentimientos.SALIDA_RECOGIDA', 'consentimiento'));
  const e = valido();
  assert.equal((await guardar(e)).r.status, 200);
  assert.ok(tiene((await guardar(e, { exencionActiva: async () => true })).r, 'consentimientos.EXENCION_RESPONSABILIDAD', 'consentimiento'));
});

test('tutores: exactamente un firmante principal; el segundo es opcional; máximo 2', async () => {
  let p = valido(); p.tutores[1].es_firmante_principal = true;
  assert.ok(tiene((await guardar(p)).r, 'tutores', 'firmante_principal'));
  p = valido(); p.tutores[0].es_firmante_principal = false;
  assert.ok(tiene((await guardar(p)).r, 'tutores', 'firmante_principal'));
  p = valido(); p.tutores = [tutor(true)];
  const { r } = await guardar(p);
  assert.equal(r.status, 200);
  assert.ok(r.body.avisos.some((a: any) => a.campo === 'tutores[1]'));
  p = valido(); p.tutores = [tutor(true), tutor(false, 'X1234567L'), tutor(false, '00000001R')];
  assert.ok(tiene((await guardar(p)).r, 'tutores', 'num_tutores'));
});

test('privacidad: la RPC recibe salud e IBAN solo cifrados (nada en claro) y se pueden descifrar', async () => {
  const p = valido();
  p.pago = { periodicidad: 'MENSUAL', forma_pago: 'DOMICILIACION', titular_cuenta: 'Titular Ficticio', iban: 'ES91 2100 0418 4502 0005 1332', mandato_sepa_aceptado: true };
  const { r, cap } = await guardar(p);
  assert.equal(r.status, 200);
  const enviado = cap.llamadas[0].p;
  const texto = JSON.stringify(enviado);
  assert.ok(!texto.includes('ALERGIA-SECRETA-PRUEBA'), 'alergias en claro');
  assert.ok(!texto.includes('ES9121000418450200051332') && !texto.includes('ES91 2100'), 'IBAN en claro');
  assert.equal(enviado.pago.iban, undefined);
  assert.equal(enviado.salud.alergias, undefined);
  const sal = JSON.parse(await descifrar(claves, enviado.salud.datos_cifrados, enviado.salud.key_version, 'salud'));
  assert.equal(sal.alergias.texto, 'ALERGIA-SECRETA-PRUEBA');
  assert.equal(await descifrar(claves, enviado.pago.iban_cifrado, enviado.pago.key_version, 'iban'), 'ES9121000418450200051332');
  // el contexto autenticado impide reutilizar un texto cifrado en otro campo
  await assert.rejects(() => descifrar(claves, enviado.pago.iban_cifrado, enviado.pago.key_version, 'salud'));
});

test('cifrado: AES-GCM con IV aleatorio, versión de clave y rotación', async () => {
  const a = await cifrar(claves, 'dato ficticio', 'salud');
  const b = await cifrar(claves, 'dato ficticio', 'salud');
  assert.notEqual(a.b64, b.b64);
  assert.equal(a.version, 2);
  const antigua = clavesDeEntorno((k) => ({ ...ENTORNO, INSCRIPCION_CLAVE_ACTUAL: '1' })[k]);
  const c = await cifrar(antigua, 'x', 'salud');
  assert.equal(c.version, 1);
  assert.equal(await descifrar(claves, c.b64, 1, 'salud'), 'x'); // las versiones antiguas siguen descifrando
  const manipulado = Buffer.from(a.b64, 'base64'); manipulado[20] ^= 1;
  await assert.rejects(() => descifrar(claves, manipulado.toString('base64'), a.version, 'salud'));
  assert.throws(() => clavesDeEntorno(() => undefined), /CLAVE_NO_CONFIGURADA/);
  assert.throws(() => clavesDeEntorno((k) => ({ INSCRIPCION_CLAVE_ACTUAL: '1', INSCRIPCION_CLAVE_V1: b64(16) })[k]), /CLAVE_INVALIDA/);
});

test('errores de la BD: solo se traspasa un código conocido; nunca el mensaje (podría contener datos)', async () => {
  let { r } = await guardar(valido(), { rpc: async () => ({ data: null, error: { message: 'SIN_PERMISO' } }) });
  assert.deepEqual([r.status, r.body], [403, { error: 'SIN_PERMISO' }]);
  ({ r } = await guardar(valido(), { rpc: async () => ({ data: null, error: { message: 'duplicate key value (documento)=(12345678Z)' } }) }));
  assert.deepEqual([r.status, r.body], [500, { error: 'ERROR_INTERNO' }]);
  assert.ok(!JSON.stringify(r.body).includes('12345678Z'));
});

test('logs: guardar una inscripción no escribe datos personales ni de salud en consola', async () => {
  const salida: string[] = [];
  const originales = { log: console.log, info: console.info, warn: console.warn, error: console.error, debug: console.debug };
  for (const k of Object.keys(originales)) (console as any)[k] = (...a: any[]) => salida.push(a.map(String).join(' '));
  try {
    const p = valido(); p.tutores[0].email = 'privado@ejemplo.test';
    await guardar(p);
    const mal = valido(); mal.alumno.documento_numero = '12345678A';
    await guardar(mal);
  } finally {
    Object.assign(console, originales);
  }
  const todo = salida.join('\n');
  for (const secreto of ['ALERGIA-SECRETA-PRUEBA', 'privado@ejemplo.test', '12345678', 'Ficticio', '600000001']) assert.ok(!todo.includes(secreto), secreto);
});
