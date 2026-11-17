// Lectura de una inscripción con datos de salud/IBAN, FILTRADA EN SERVIDOR según el rol.
// El perfil lo decide la base de datos (nunca el cliente). Sin APIs de Deno ni de Supabase (se prueba con node --test).
// Nunca se escribe en logs ni en errores ningún dato de la inscripción.
import { type Claves, descifrar } from "../guardar-inscripcion/cifrado.ts";

// deno-lint-ignore no-explicit-any
type Rec = Record<string, any>;

export type DepsLeer = {
  claves: Claves;
  /** public.leer_inscripcion_servidor(p_usuario, p_inscripcion) */
  rpc: (usuario: string, inscripcion: string) => Promise<{ data: Rec | null; error: { message: string } | null }>;
};
export type Respuesta = { status: number; body: Rec };

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export async function leerInscripcion(usuario: string, entrada: unknown, deps: DepsLeer): Promise<Respuesta> {
  const id = (entrada as Rec | null)?.inscripcion_id;
  if (typeof id !== "string" || !UUID.test(id)) return { status: 400, body: { error: "PAYLOAD_INVALIDO" } };

  const { data, error } = await deps.rpc(usuario, id);
  if (error || !data) {
    // «No existe» y «no es tuyo» son indistinguibles: no se revela qué inscripciones existen.
    return error?.message.includes("SIN_PERMISO") ? { status: 403, body: { error: "SIN_PERMISO" } } : { status: 500, body: { error: "ERROR_INTERNO" } };
  }

  try {
    const salud: Rec = data.salud_b64 ? JSON.parse(await descifrar(deps.claves, data.salud_b64, data.salud_key_version, "salud")) : {};

    if (data.perfil === "ENTRENADOR") {
      // LISTA BLANCA: nivel, grupo, alergias y contacto de emergencia (+ nombre, que ya ve en su plantilla).
      // Nada más del bloque de salud (medicación, lesiones, enfermedades…) ni de la inscripción sale de aquí.
      return {
        status: 200,
        body: {
          perfil: "ENTRENADOR",
          inscripcion_id: data.inscripcion_id,
          nombre: data.nombre,
          apellidos: data.apellidos,
          nivel: data.nivel,
          grupo: data.grupo ?? null,
          alergias: salud.alergias ?? null,
          contacto_emergencia: {
            nombre: salud.emergencia_nombre ?? null,
            telefono: salud.emergencia_telefono ?? null,
            parentesco: salud.emergencia_parentesco ?? null,
          },
        },
      };
    }

    if (data.perfil === "COMPLETO") {
      const datos: Rec = { ...data.datos, salud };
      if (data.iban_b64) datos.pago = { ...datos.pago, iban: await descifrar(deps.claves, data.iban_b64, data.iban_key_version, "iban") };
      return { status: 200, body: { perfil: "COMPLETO", inscripcion_id: data.inscripcion_id, estado: data.estado, datos } };
    }
  } catch {
    return { status: 500, body: { error: "ERROR_INTERNO" } }; // no descifrable: ni bytes ni detalles
  }
  return { status: 403, body: { error: "SIN_PERMISO" } };
}
