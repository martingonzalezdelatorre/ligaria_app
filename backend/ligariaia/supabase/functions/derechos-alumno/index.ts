// Edge Function `derechos-alumno`: exportación (acceso/portabilidad) y supresión de los datos de un alumno.
// Permisos y modo de supresión los decide la base de datos. Cada acción queda en registro_acceso (sin contenido).
// No escribe datos personales en logs.
import { createClient } from "npm:@supabase/supabase-js@2";
import { clavesDeEntorno } from "../guardar-inscripcion/cifrado.ts";
import { derechosAlumno } from "./derechos.ts";

const cors = () => ({
  "Access-Control-Allow-Origin": Deno.env.get("ALLOWED_ORIGIN") ?? "",
  "Access-Control-Allow-Headers": "authorization, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
});
const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors(), "Content-Type": "application/json", "Cache-Control": "no-store" } });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors() });
  if (req.method !== "POST") return json(405, { error: "METODO_NO_PERMITIDO" });

  const jwt = req.headers.get("authorization")?.replace(/^Bearer\s+/i, "");
  if (!jwt) return json(401, { error: "NO_AUTENTICADO" });
  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data: u, error: eAuth } = await admin.auth.getUser(jwt);
  if (eAuth || !u.user) return json(401, { error: "NO_AUTENTICADO" });

  let entrada: unknown;
  try {
    entrada = await req.json();
  } catch {
    return json(400, { error: "PAYLOAD_INVALIDO" });
  }
  let claves;
  try {
    claves = clavesDeEntorno((k) => Deno.env.get(k));
  } catch {
    return json(500, { error: "ERROR_INTERNO" });
  }

  const llamar = (fn: string) => async (usuario: string, jugador: string) => {
    const { data, error } = await admin.rpc(fn, { p_usuario: usuario, p_jugador: jugador });
    return { data: data ?? null, error: error ? { message: error.message } : null };
  };
  const r = await derechosAlumno(u.user.id, entrada, {
    claves,
    exportar: llamar("exportar_alumno_servidor"),
    suprimir: llamar("suprimir_alumno_servidor"),
  });
  return json(r.status, r.body);
});
