// Orquestación del guardado: validar → cifrar salud e IBAN → llamar a la RPC transaccional.
// Sin APIs de Deno ni de Supabase: las dependencias se inyectan (se prueba con node --test).
// Nunca se escribe en logs ni en errores ningún dato del payload.
import { type Claves, cifrar } from "./cifrado.ts";
import { type Incidencia, soloErrores, validarPayload } from "./validacion.ts";

// deno-lint-ignore no-explicit-any
type Rec = Record<string, any>;

export type Deps = {
  claves: Claves;
  hoy: Date;
  exencionActiva: (organizacionId: string) => Promise<boolean>;
  /** public.guardar_inscripcion_servidor(p_usuario, p) */
  rpc: (usuarioId: string, payload: Rec) => Promise<{ data: Rec | null; error: { message: string } | null }>;
};

export type Respuesta = { status: number; body: Rec };

const CODIGOS_RPC: Record<string, number> = {
  SIN_PERMISO: 403, INSCRIPCION_EN_BAJA: 403, TUTOR_EXISTENTE: 409, TUTOR_ACTUAL_REQUERIDO: 422, TUTORES_INVALIDOS: 422,
  FIRMANTE_INVALIDO: 422, CONSENTIMIENTO_OBLIGATORIO: 422, TEXTO_NO_VIGENTE: 422, PAYLOAD_INVALIDO: 422, ORGANIZACION_INVALIDA: 422,
};

/** Datos de salud que se cifran como un único bloque (no se pueden buscar ni filtrar por ellos). */
const camposSalud = (s: Rec) => ({
  emergencia_nombre: s.emergencia_nombre, emergencia_telefono: s.emergencia_telefono,
  emergencia_parentesco: s.emergencia_parentesco, alergias: s.alergias, enfermedades: s.enfermedades,
  medicacion: s.medicacion ?? null, lesiones: s.lesiones ?? null, tiene_certificado_medico: s.tiene_certificado_medico === true,
  certificado_fecha: s.certificado_fecha ?? null, tarjeta_sanitaria_o_seguro: s.tarjeta_sanitaria_o_seguro ?? null,
  declaracion_aptitud: s.declaracion_aptitud === true,
});

export async function guardarInscripcion(usuarioId: string, entrada: unknown, deps: Deps): Promise<Respuesta> {
  if (typeof entrada !== "object" || entrada === null || Array.isArray(entrada)) {
    return { status: 400, body: { error: "PAYLOAD_INVALIDO" } };
  }
  const p = entrada as Rec;
  if (typeof p.organizacion_id !== "string" || typeof p.temporada !== "string" || !p.temporada.trim()) {
    return { status: 400, body: { error: "PAYLOAD_INVALIDO" } };
  }

  const incidencias: Incidencia[] = validarPayload(p, deps.hoy, { exencionActiva: await deps.exencionActiva(p.organizacion_id) });
  const errores = soloErrores(incidencias);
  if (errores.length) return { status: 422, body: { error: "VALIDACION", errores } };

  // Cifrado: la RPC solo recibe texto cifrado (base64) de salud e IBAN.
  const salud = await cifrar(deps.claves, JSON.stringify(camposSalud(p.salud)), "salud");
  const pago: Rec = { ...p.pago };
  delete pago.iban;
  if (p.pago?.forma_pago === "DOMICILIACION") {
    const iban = await cifrar(deps.claves, String(p.pago.iban).replace(/\s/g, "").toUpperCase(), "iban");
    pago.iban_cifrado = iban.b64;
    pago.key_version = iban.version;
  }
  const paraRpc: Rec = {
    ...p,
    salud: { datos_cifrados: salud.b64, key_version: salud.version },
    pago,
  };

  const { data, error } = await deps.rpc(usuarioId, paraRpc);
  if (error) {
    // Solo se traspasa el código conocido; el resto es un error interno sin detalle (podría contener datos).
    const codigo = Object.keys(CODIGOS_RPC).find((c) => error.message.includes(c));
    return codigo ? { status: CODIGOS_RPC[codigo], body: { error: codigo } } : { status: 500, body: { error: "ERROR_INTERNO" } };
  }
  return { status: 200, body: { ...data, avisos: incidencias.filter((i) => i.severidad === "aviso") } };
}
