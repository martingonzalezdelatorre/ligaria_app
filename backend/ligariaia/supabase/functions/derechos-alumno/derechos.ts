// Derechos del interesado sobre un alumno: EXPORTAR (acceso/portabilidad) y SUPRIMIR.
// El permiso y el modo de supresión (anonimizar o eliminar) los decide la base de datos, nunca el cliente.
// Sin APIs de Deno ni de Supabase (se prueba con node --test). Nunca se escriben datos personales en logs ni errores.
import { type Claves, descifrar } from "../guardar-inscripcion/cifrado.ts";

// deno-lint-ignore no-explicit-any
type Rec = Record<string, any>;
type Rpc = { data: Rec | null; error: { message: string } | null };

export type DepsDerechos = {
  claves: Claves;
  exportar: (usuario: string, jugador: string) => Promise<Rpc>;
  suprimir: (usuario: string, jugador: string) => Promise<Rpc>;
};
export type Respuesta = { status: number; body: Rec };

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const sinPermiso = (e: { message: string } | null) => e?.message.includes("SIN_PERMISO") ?? false;

export async function derechosAlumno(usuario: string, entrada: unknown, deps: DepsDerechos): Promise<Respuesta> {
  const accion = (entrada as Rec | null)?.accion;
  const jugador = (entrada as Rec | null)?.jugador_id;
  if ((accion !== "EXPORTAR" && accion !== "SUPRIMIR") || typeof jugador !== "string" || !UUID.test(jugador)) {
    return { status: 400, body: { error: "PAYLOAD_INVALIDO" } };
  }

  if (accion === "SUPRIMIR") {
    const { data, error } = await deps.suprimir(usuario, jugador);
    if (error || !data) return sinPermiso(error) ? { status: 403, body: { error: "SIN_PERMISO" } } : { status: 500, body: { error: "ERROR_INTERNO" } };
    return { status: 200, body: { modo: data.modo } };
  }

  const { data, error } = await deps.exportar(usuario, jugador);
  if (error || !data) return sinPermiso(error) ? { status: 403, body: { error: "SIN_PERMISO" } } : { status: 500, body: { error: "ERROR_INTERNO" } };
  try {
    const inscripciones: Rec[] = [];
    for (const i of data.inscripciones as Rec[]) {
      const salud: Rec = i.salud_b64 ? JSON.parse(await descifrar(deps.claves, i.salud_b64, i.salud_key_version, "salud")) : {};
      const datos: Rec = { ...i.datos, salud };
      if (i.iban_b64) datos.pago = { ...datos.pago, iban: await descifrar(deps.claves, i.iban_b64, i.iban_key_version, "iban") };
      inscripciones.push({
        inscripcion_id: i.inscripcion_id, estado: i.estado, fecha_inscripcion: i.fecha_inscripcion, fecha_inicio: i.fecha_inicio,
        fecha_baja: i.fecha_baja, firmada_en: i.firmada_en, mandato_referencia: i.mandato_referencia, mandato_fecha: i.mandato_fecha,
        historial_consentimientos: i.historial_consentimientos, datos,
      });
    }
    return { status: 200, body: { formato: "ligaria-exportacion-alumno/1", jugador_id: data.jugador_id, inscripciones } };
  } catch {
    return { status: 500, body: { error: "ERROR_INTERNO" } };
  }
}
