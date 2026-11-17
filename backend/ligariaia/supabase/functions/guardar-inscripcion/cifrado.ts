// Cifrado en reposo a nivel de aplicación: AES-256-GCM con WebCrypto (Deno y Node).
// Las claves vienen SOLO de variables de entorno / secretos de Supabase, nunca del repositorio:
//   INSCRIPCION_CLAVE_ACTUAL = <n>            versión con la que se cifra
//   INSCRIPCION_CLAVE_V<n>   = <base64 de 32 bytes>   (permite rotar: las versiones antiguas siguen descifrando)
// Formato: base64( iv[12] || ciphertext+tag ). El «contexto» (p. ej. 'salud', 'iban') va como datos asociados
// autenticados: un texto cifrado para un uso no se puede reutilizar en otro.

export type Claves = { actual: number; porVersion: Map<number, Uint8Array> };

const aB64 = (b: Uint8Array) => btoa(String.fromCharCode(...b));
const deB64 = (s: string) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));

export function clavesDeEntorno(get: (k: string) => string | undefined): Claves {
  const actual = Number(get("INSCRIPCION_CLAVE_ACTUAL"));
  if (!Number.isInteger(actual) || actual < 1) throw new Error("CLAVE_NO_CONFIGURADA");
  const porVersion = new Map<number, Uint8Array>();
  for (let v = 1; v <= actual; v++) {
    const b64 = get(`INSCRIPCION_CLAVE_V${v}`);
    if (!b64) continue;
    const k = deB64(b64);
    if (k.length !== 32) throw new Error("CLAVE_INVALIDA");
    porVersion.set(v, k);
  }
  if (!porVersion.has(actual)) throw new Error("CLAVE_NO_CONFIGURADA");
  return { actual, porVersion };
}

const importar = (k: Uint8Array) => crypto.subtle.importKey("raw", k, "AES-GCM", false, ["encrypt", "decrypt"]);
const aad = (contexto: string) => new TextEncoder().encode(contexto);

export async function cifrar(claves: Claves, texto: string, contexto: string): Promise<{ b64: string; version: number }> {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const key = await importar(claves.porVersion.get(claves.actual)!);
  const ct = new Uint8Array(
    await crypto.subtle.encrypt({ name: "AES-GCM", iv, additionalData: aad(contexto) }, key, new TextEncoder().encode(texto)),
  );
  const out = new Uint8Array(iv.length + ct.length);
  out.set(iv);
  out.set(ct, iv.length);
  return { b64: aB64(out), version: claves.actual };
}

export async function descifrar(claves: Claves, b64: string, version: number, contexto: string): Promise<string> {
  const k = claves.porVersion.get(version);
  if (!k) throw new Error("CLAVE_NO_CONFIGURADA");
  const buf = deB64(b64);
  const pt = await crypto.subtle.decrypt(
    { name: "AES-GCM", iv: buf.slice(0, 12), additionalData: aad(contexto) },
    await importar(k),
    buf.slice(12),
  );
  return new TextDecoder().decode(pt);
}
