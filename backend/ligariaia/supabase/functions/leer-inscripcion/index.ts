// Edge Function `leer-inscripcion`: devuelve una inscripción con salud/IBAN descifrados, filtrada por rol
// (tutor y administración: completa; entrenador: solo nivel, grupo, alergias y contacto de emergencia).
// Cada lectura queda en registro_acceso (quién, qué, cuándo; sin contenido). No escribe datos en logs.
import { createClient } from "npm:@supabase/supabase-js@2";
import { clavesDeEntorno } from "../guardar-inscripcion/cifrado.ts";
import { leerInscripcion } from "./leer.ts";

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

  const r = await leerInscripcion(u.user.id, entrada, {
    claves,
    rpc: async (usuario, inscripcion) => {
      const { data, error } = await admin.rpc("leer_inscripcion_servidor", { p_usuario: usuario, p_inscripcion: inscripcion });
      return { data: data ?? null, error: error ? { message: error.message } : null };
    },
  });
  return json(r.status, r.body);
});
