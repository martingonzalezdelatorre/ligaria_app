// Edge Function `guardar-inscripcion`: guarda (crea o edita) la inscripción de un menor.
// Autentica con el JWT del usuario, valida, cifra salud e IBAN con AES-256-GCM y delega en la RPC
// transaccional public.guardar_inscripcion_servidor (solo ejecutable con service_role).
//
// Secretos (supabase secrets set ...):
//   INSCRIPCION_CLAVE_ACTUAL   versión de clave con la que se cifra (entero ≥ 1)
//   INSCRIPCION_CLAVE_V<n>     clave AES-256 en base64 (32 bytes), p. ej. `openssl rand -base64 32`
//   ALLOWED_ORIGIN (opcional)  origen web permitido para CORS (por defecto no se abre a ninguno)
// Esta función NO escribe nunca datos del payload en logs.
import { createClient } from "npm:@supabase/supabase-js@2";
import { clavesDeEntorno } from "./cifrado.ts";
import { guardarInscripcion } from "./guardar.ts";

const cors = () => ({
  "Access-Control-Allow-Origin": Deno.env.get("ALLOWED_ORIGIN") ?? "",
  "Access-Control-Allow-Headers": "authorization, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
});
const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors(), "Content-Type": "application/json" } });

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
    return json(500, { error: "ERROR_INTERNO" }); // sin clave no se guarda nada sensible
  }

  const r = await guardarInscripcion(u.user.id, entrada, {
    claves,
    hoy: new Date(),
    exencionActiva: async (org) => {
      const { data } = await admin.from("config_escuela").select("exencion_activa").eq("organizacion_id", org).maybeSingle();
      return data?.exencion_activa === true;
    },
    rpc: async (usuario, payload) => {
      const { data, error } = await admin.rpc("guardar_inscripcion_servidor", { p_usuario: usuario, p: payload });
      return { data, error: error ? { message: error.message } : null };
    },
  });
  return json(r.status, r.body);
});
