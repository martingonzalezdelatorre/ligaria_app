// Edge Function `borrador-inscripcion`: guarda, lee y borra el borrador de inscripción del usuario autenticado.
// Cifra el borrador entero con AES-256-GCM (mismos secretos que `guardar-inscripcion`). No escribe nunca
// datos del borrador en logs.
import { createClient } from "npm:@supabase/supabase-js@2";
import { clavesDeEntorno } from "../guardar-inscripcion/cifrado.ts";
import { gestionarBorrador } from "./borrador.ts";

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
    return json(500, { error: "ERROR_INTERNO" });
  }

  const r = await gestionarBorrador(u.user.id, entrada, {
    claves,
    guardar: async (a) => {
      const { data, error } = await admin.rpc("guardar_borrador_servidor", {
        p_usuario: a.usuario, p_org: a.org, p_jugador: a.jugador, p_payload_b64: a.payloadB64,
        p_key_version: a.keyVersion, p_paso: a.paso,
      });
      return { expiraEn: (data as string | null) ?? null, error: error?.message ?? null };
    },
    leer: async (usuario, org, jugador) => {
      const { data, error } = await admin.rpc("leer_borrador_servidor", { p_usuario: usuario, p_org: org, p_jugador: jugador });
      return { data: data ?? null, error: error?.message ?? null };
    },
    borrar: async (usuario, org, jugador) => {
      const { error } = await admin.rpc("borrar_borrador_servidor", { p_usuario: usuario, p_org: org, p_jugador: jugador });
      return { error: error?.message ?? null };
    },
  });
  return json(r.status, r.body);
});
