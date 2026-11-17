// Borradores de inscripción: se guardan en servidor, vinculados al usuario, CIFRADOS ENTEROS (AES-256-GCM) y caducan.
// Sin APIs de Deno ni de Supabase: las dependencias se inyectan (se prueba con node --test).
// Nunca se escribe en logs ni en errores ningún dato del borrador.
import { type Claves, cifrar, descifrar } from "../guardar-inscripcion/cifrado.ts";

// deno-lint-ignore no-explicit-any
type Rec = Record<string, any>;

export type DepsBorrador = {
  claves: Claves;
  guardar: (a: { usuario: string; org: string; jugador: string | null; payloadB64: string; keyVersion: number; paso: number }) =>
    Promise<{ expiraEn: string | null; error: string | null }>;
  leer: (usuario: string, org: string, jugador: string | null) =>
    Promise<{ data: { payload_b64: string; key_version: number; paso: number; expira_en: string } | null; error: string | null }>;
  borrar: (usuario: string, org: string, jugador: string | null) => Promise<{ error: string | null }>;
};

export type Respuesta = { status: number; body: Rec };

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MAX_BYTES = 256 * 1024; // un borrador de inscripción es pequeño; evita abusos

const errorRpc = (m: string): Respuesta =>
  m.includes("SIN_PERMISO") ? { status: 403, body: { error: "SIN_PERMISO" } } : { status: 500, body: { error: "ERROR_INTERNO" } };

export async function gestionarBorrador(usuario: string, entrada: unknown, deps: DepsBorrador): Promise<Respuesta> {
  if (typeof entrada !== "object" || entrada === null || Array.isArray(entrada)) return { status: 400, body: { error: "PAYLOAD_INVALIDO" } };
  const e = entrada as Rec;
  const org = e.organizacion_id;
  const jugador = e.jugador_id ?? null;
  if (typeof org !== "string" || !UUID.test(org) || (jugador !== null && (typeof jugador !== "string" || !UUID.test(jugador)))) {
    return { status: 400, body: { error: "PAYLOAD_INVALIDO" } };
  }

  switch (e.accion) {
    case "guardar": {
      const paso = Number(e.paso);
      const json = JSON.stringify(e.datos ?? null);
      if (typeof e.datos !== "object" || e.datos === null || Array.isArray(e.datos) || !Number.isInteger(paso) || paso < 1 || paso > 20 ||
        json.length > MAX_BYTES) {
        return { status: 400, body: { error: "PAYLOAD_INVALIDO" } };
      }
      const c = await cifrar(deps.claves, json, "borrador");
      const r = await deps.guardar({ usuario, org, jugador, payloadB64: c.b64, keyVersion: c.version, paso });
      return r.error ? errorRpc(r.error) : { status: 200, body: { expira_en: r.expiraEn } };
    }
    case "obtener": {
      const r = await deps.leer(usuario, org, jugador);
      if (r.error) return errorRpc(r.error);
      if (!r.data) return { status: 200, body: { borrador: null } };
      try {
        const datos = JSON.parse(await descifrar(deps.claves, r.data.payload_b64, r.data.key_version, "borrador"));
        return { status: 200, body: { borrador: { datos, paso: r.data.paso, expira_en: r.data.expira_en } } };
      } catch {
        return { status: 500, body: { error: "ERROR_INTERNO" } }; // no descifrable: nunca se devuelven bytes ni detalles
      }
    }
    case "borrar": {
      const r = await deps.borrar(usuario, org, jugador);
      return r.error ? errorRpc(r.error) : { status: 200, body: { ok: true } };
    }
    default:
      return { status: 400, body: { error: "PAYLOAD_INVALIDO" } };
  }
}
